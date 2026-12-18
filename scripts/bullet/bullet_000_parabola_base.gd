extends Bullet000Base
class_name Bullet000ParabolaBase

## 抛物线运行的最大误差, 敌人从瞄准时移动超过该值, 子弹不会进行修正
@export var max_diff_x: float = 200
## 控制抛物线的顶点高度 (调节上下弯曲的程度)
@export var parabola_height: float = -300
## 抛物线(贝塞尔曲线)子弹需要根据敌人位置每帧更新(_ready之前赋值)
var target_enemy: Character000Base
## 敌人最终位置，敌人死亡时位置不变
var enemy_last_global_pos: Vector2
## 手动瞄准地面时，落点同时决定碎片和地面阴影的位置。
# 草坪探路的首投和瞄准预览共用这条抛物线。升高量取自原版同一行直投的实测顶点。
class LawnArc:
	const RISE := 218.2
	const GRAVITY := Bullet000ParabolaBase.UMBRELLA_GRAVITY
	var origin: Vector2
	var rise: float
	var peak_time: float
	var duration: float
	var velocity_x: float

	func _init(start: Vector2, target: Vector2, height := RISE) -> void:
		origin = start
		rise = height
		peak_time = sqrt(2.0 * rise / GRAVITY)
		aim_at(target)

	func time_at_height(y: float) -> float:
		return peak_time + sqrt(maxf(0.0, 2.0 * (y - origin.y + rise) / GRAVITY))

	func aim_at(target: Vector2) -> void:
		duration = time_at_height(target.y)
		velocity_x = (target.x - origin.x) / duration

	func sample(time: float) -> Vector2:
		var dt := time - peak_time
		return origin + Vector2(velocity_x * time, 0.5 * GRAVITY * dt * dt - rise)


var _step_start: Vector2
var _lawn_arc: LawnArc
var targets_ground := false
## 敌人移动距离(大于最大距离后,子弹不进行修正)
var curr_diff_x: float
## 上一物理帧敌人受击框的 x（累计「敌人自己走了多远」用）
## INF = 还没记过，第一帧只记不累加（避免把 0→实际坐标 的跳变算成位移）
var _last_enemy_box_x: float = INF
## 贝塞尔曲线当前时间
var current_time = 0.0
## 贝塞尔曲线的控制点1
var start_control_point: Vector2
## 开始时全局位置
var start_global_pos:Vector2
## 子弹移动的总时间(控制点到起点和终点距离和/速度)
var all_time:float
const UMBRELLA_DAMAGE_MULTIPLIER := 2
var umbrella_damage_multiplier := 1
var _reserved_hp: HpComponentZombie
var _reserved_damage := 0
const UMBRELLA_LAUNCH_MULTIPLIER := 1.2
const UMBRELLA_GRAVITY := 1200.0
var _umbrella_arc_active := false
var _umbrella_saved_body_z: int
var _umbrella_saved_relative: bool
var _umbrella_body_raised := false
var _umbrella_peak_time: float
var _umbrella_vertex: Vector2
var _pult_source_x := INF
var _relay_umbrella: Plant038UmbrellaLeaf
var _ground_relay_targets: Callable
var _aimed_relay_target: Zombie000Base
var _relay_time_scale := 1.0
var _flying_to_umbrella := false
@onready var _projectile_shape: CollisionShape2D = $Area2DAttack/CollisionShape2D
var _relay_aim: Vector2
var _last_umbrella_head: Vector2
var _relay_velocity_x := 0.0
var _falling_without_umbrella := false
var _fall_start_time := 0.0
var _fall_start_pos: Vector2
var _relay_peak_t: float
var _relay_peak_y: float
const NORMAL_END_OFFSET := Vector2(0, -100)
const UMBRELLA_CONTACT_OFFSET_Y := 30.0

#region 影子相关
## 当前场景是否有斜坡,有斜坡的场景每帧检测斜面位置
var is_have_slope:=false
## 影子全局位置y,
## 该值默认为当前行僵尸出现位置y
## 有斜面时更新该值,更新影子对应位置
var global_pos_y_shadow:float
#endregion

#region 被弹开
## 是否被弹开
var is_bounce:=false
## 是否弹开更新曲线
var is_bounce_update:=false
## 弹开的起点
var start_global_pos_on_bounce:Vector2
## 弹开的终点
var end_global_pos_on_bounce:Vector2
## 第一控制点
var start_control_point_on_bounce:Vector2
#endregion

func _ready() -> void:
	super()
	if targets_ground:
		global_pos_y_shadow = enemy_last_global_pos.y
		_flying_to_umbrella = is_instance_valid(_relay_umbrella) and _can_relay_in_lane(_relay_umbrella)
		start_global_pos = global_position
		var aim := _umbrella_contact(_relay_umbrella.projectile_head_position()) if _flying_to_umbrella else enemy_last_global_pos
		_lawn_arc = LawnArc.new(start_global_pos, aim)
	else:
		_start_normal_throw()
		is_have_slope = is_instance_valid(Global.main_game.main_game_slope)
		global_pos_y_shadow = Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
		_prepare_umbrella_relay()
	update_shadow_global_pos()


## 抛物线初始化子弹属性
## [Enemy: Character000Base]: 敌人
## [EnemyGloPos:Vector2]:敌人位置,发射单位赋值,若发射时敌人死亡,使用该位置
func init_bullet(bullet_paras:Dictionary[E_InitParasAttr,Variant]):
	super(bullet_paras)

	## 抛物线子弹初始化
	## ⚠️ 投手是「冷却到点锁目标 → 播攻击动画 → 播到出手帧才发子弹」，
	## 中间隔了大半秒，这期间目标可能已经被别的植物打死并 queue_free。
	## 此时传进来的是「已释放对象」，直接赋给 target_enemy 会抛：
	## Invalid assignment of property or key 'target_enemy' with value of type 'previously freed'
	## 这种情况退化成 null，抛物线依旧按 EnemyGloPos 记录的锁定位置飞（原版设计：
	## 「若发射时敌人死亡,使用该位置」），命中空气后自行销毁。
	var locked_enemy: Variant = bullet_paras.get(E_InitParasAttr.Enemy, null)
	self.target_enemy = locked_enemy if is_instance_valid(locked_enemy) else null

	self.enemy_last_global_pos = bullet_paras[E_InitParasAttr.EnemyGloPos]
	_pult_source_x = bullet_paras.get(E_InitParasAttr.PultSourceX, INF)


func _start_normal_throw() -> void:
	reset_aim_tracking()
	current_time = 0.0
	start_global_pos = global_position
	if is_instance_valid(target_enemy) and is_instance_valid(target_enemy.hurt_box_component):
		enemy_last_global_pos = target_enemy.hurt_box_component.global_position
	_set_normal_arc(enemy_last_global_pos)


static func throw_control_point(origin: Vector2, destination: Vector2, height: float) -> Vector2:
	return Vector2((origin.x + destination.x) * 0.5, minf(origin.y, destination.y) + height)


func _set_normal_arc(destination: Vector2) -> void:
	start_control_point = throw_control_point(global_position, destination, parabola_height)
	all_time = (start_control_point.distance_to(global_position) + start_control_point.distance_to(destination)) / speed


func _can_relay_in_lane(umbrella: Plant038UmbrellaLeaf) -> bool:
	return umbrella.is_inside_tree() \
		and not umbrella.is_death and not umbrella.is_queued_for_deletion() \
		and umbrella.lane == lane \
		and (targets_ground or (is_instance_valid(umbrella.plant_cell) and umbrella.plant_cell.row_col.x == lane))


## 独立场景没有主关卡的格子和僵尸管理器。接球时再读取当前的活目标。
func configure_ground_throw(umbrella: Plant038UmbrellaLeaf, source_x: float, targets: Callable,
		time_scale: float, aimed_target: Zombie000Base = null) -> void:
	targets_ground = true
	_aimed_relay_target = aimed_target
	_relay_umbrella = umbrella
	_pult_source_x = source_x
	_ground_relay_targets = targets
	# 整体加速时间，避免加倍初速让反弹高度变成四倍。
	_relay_time_scale = time_scale


func _find_level_umbrella() -> void:
	# 出手前目标可能已死亡或被释放，已起手的一发仍按记录的落点选伞。
	if is_instance_valid(target_enemy) and target_enemy.lane != lane:
		return
	var rows := Global.main_game.plant_cell_manager.all_plant_cells
	if lane < 0 or lane >= rows.size():
		return
	var live_target := is_instance_valid(target_enemy) and not target_enemy.is_death
	var target_x := target_enemy.global_position.x if live_target else enemy_last_global_pos.x
	var nearest_distance := absf(target_x - _pult_source_x)
	for cell: PlantCell in rows[lane]:
		var plant: Variant = cell.plant_in_cell.get(Global.PlacePlantInCell.Norm)
		if not is_instance_valid(plant) or not plant is Plant038UmbrellaLeaf:
			continue
		var umbrella: Plant038UmbrellaLeaf = plant
		if not _can_relay_in_lane(umbrella) or umbrella.plant_cell != cell:
			continue
		var x := umbrella.global_position.x
		var distance := absf(x - _pult_source_x)
		if x > minf(_pult_source_x, target_x) and x < maxf(_pult_source_x, target_x) and distance < nearest_distance:
			_relay_umbrella = umbrella
			nearest_distance = distance


func _prepare_umbrella_relay() -> void:
	if not is_finite(_pult_source_x) or bullet_camp != Global.CharacterType.Plant:
		return
	_find_level_umbrella()
	if is_instance_valid(_relay_umbrella) and _can_relay_in_lane(_relay_umbrella):
		var live_target := is_instance_valid(target_enemy) and not target_enemy.is_death
		_flying_to_umbrella = true
		var contact := _relay_umbrella.projectile_head_position()
		_last_umbrella_head = contact
		# 按伞所在位置的僵尸脚底高度建立普通弹道，保留投手自身的瞄准偏移。
		var feet := Vector2(contact.x, Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y)
		if is_have_slope:
			feet.y += Global.main_game.main_game_slope.get_all_slope_y(contact.x)
		_set_normal_arc(feet)
		var aim_offset := get_aim_global_pos(target_enemy) - enemy_last_global_pos if live_target else Vector2(0, -20)
		_relay_aim = feet + aim_offset
		# 仅在发射时求一次竖直速度为零的位置。
		var low := 0.0
		var high := 1.0
		for i in 16:
			_relay_peak_t = (low + high) * 0.5
			var tangent := start_global_pos.bezier_derivative(start_control_point,
				_relay_aim + NORMAL_END_OFFSET, _relay_aim, _relay_peak_t)
			if tangent.y < 0.0:
				low = _relay_peak_t
			else:
				high = _relay_peak_t
		_relay_peak_y = start_global_pos.bezier_interpolate(start_control_point,
			_relay_aim + NORMAL_END_OFFSET, _relay_aim, _relay_peak_t).y



static func _relay_control(origin: Vector2, destination: Vector2, height: float) -> Vector2:
	return Vector2(lerpf(origin.x, destination.x, 0.33), minf(origin.y, destination.y) - height)


static func _relay_duration(origin: Vector2, control: Vector2, destination: Vector2, flight_speed: float) -> float:
	return maxf((control.distance_to(origin) + control.distance_to(destination)) / flight_speed, 0.05)


static func umbrella_launch_speed(origin: Vector2, destination: Vector2, height: float, flight_speed: float) -> float:
	var control := _relay_control(origin, destination, maxf(absf(height) * 1.25, 300.0))
	var duration := _relay_duration(origin, control, destination, flight_speed)
	return 3.0 * (origin.y - control.y) / duration * UMBRELLA_LAUNCH_MULTIPLIER


func _start_relay_arc(destination: Vector2, height: float) -> void:
	start_global_pos = global_position
	start_control_point = _relay_control(start_global_pos, destination, height)
	current_time = 0.0
	all_time = _relay_duration(start_global_pos, start_control_point, destination, speed)


func _can_hit_before_umbrella() -> bool:
	return self is Bullet012Melon or self is Bullet015WinterMelon or self is Bullet017FireMelon


func _umbrella_contact(head: Vector2) -> Vector2:
	var bottom := _projectile_shape.shape.get_rect().end.y
	var offset := _projectile_shape.to_global(Vector2(0, bottom)).y - global_position.y
	return head + Vector2.DOWN * (UMBRELLA_CONTACT_OFFSET_Y - offset)


func _fly_to_umbrella(delta: float) -> void:
	var has_umbrella := is_instance_valid(_relay_umbrella) and _can_relay_in_lane(_relay_umbrella)
	if has_umbrella:
		_last_umbrella_head = _relay_umbrella.projectile_head_position()
	elif not _can_hit_before_umbrella():
		_leave_umbrella(false)
		return
	else:
		# 换行后解除锁定，即使伞回到原行也不再接这一发。
		_relay_umbrella = null
	var contact := _umbrella_contact(_last_umbrella_head)
	current_time += delta
	var t := minf(eased_time(minf(current_time / all_time, 1.0)), 1.0)
	_relay_aim.x = contact.x
	var pos := start_global_pos.bezier_interpolate(
		start_control_point, _relay_aim + NORMAL_END_OFFSET, _relay_aim, t)
	if not has_umbrella and t > _relay_peak_t:
		_fall_without_umbrella(delta, pos.y, t)
		return
	var previous_x := global_position.x
	# 保留普通投掷的顶点，子弹下沿到达下移后的接触点时反弹。
	if t > _relay_peak_t and pos.y >= contact.y:
		global_position = contact
		_relay_umbrella.activete_umbrella(true)
		_leave_umbrella(true)
	else:
		if t > _relay_peak_t:
			# 下降时逐渐对齐头顶，避免远投在反弹帧横向跳动。
			var alignment := smoothstep(_relay_peak_y, contact.y, pos.y)
			if _can_hit_before_umbrella():
				# 子弹临近伞面仍保留横向速度，避免此时铲伞出现直落。
				var descent := inverse_lerp(_relay_peak_y, contact.y, pos.y)
				alignment = descent * descent
			pos.x = lerpf(pos.x, contact.x, alignment)
		global_position = pos
		_relay_velocity_x = (pos.x - previous_x) / delta
	update_shadow_global_pos()


func _fall_without_umbrella(delta: float, trajectory_y: float, t: float) -> void:
	# 保留前一帧的水平速度，下降时逐渐减速，不再吸附到伞心。
	if not _falling_without_umbrella:
		_falling_without_umbrella = true
		_fall_start_pos = global_position
		_fall_start_time = current_time - delta
	var elapsed: float = current_time - _fall_start_time
	var progress := clampf(inverse_lerp(_fall_start_pos.y, _relay_aim.y, trajectory_y), 0.0, 1.0)
	var x := _fall_start_pos.x + _relay_velocity_x * elapsed * (1.0 - 0.25 * elapsed / (all_time - _fall_start_time))
	var ground_y := Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
	if is_have_slope:
		ground_y += Global.main_game.main_game_slope.get_all_slope_y(x)
	global_position = Vector2(x, trajectory_y + (ground_y - _relay_aim.y) * progress * progress)
	update_shadow_global_pos()
	if t >= 1.0:
		attack_once(null)


func can_relay_to(zombie: Zombie000Base, row: int, contact_x: float, source_x: float) -> bool:
	if not is_instance_valid(zombie) or zombie.is_death or zombie.is_queued_for_deletion():
		return false
	if zombie.lane != row or zombie.is_hypno or not (zombie.curr_be_attack_status & can_attack_zombie_status):
		return false
	if not is_instance_valid(zombie.hp_component) or zombie.hp_component.is_death:
		return false
	if not is_instance_valid(zombie.hurt_box_component) or not zombie.hurt_box_component.is_enabling:
		return false
	return (zombie.global_position.x - contact_x) * signf(contact_x - source_x) >= 0.0


## 预览与实际反弹共用选敌逻辑。只有实际接球时才登记在途伤害。
func choose_umbrella_target(candidates: Array, row: int, contact: Vector2, source_x: float) -> Zombie000Base:
	var forward := signf(contact.x - source_x)
	var chosen: Zombie000Base
	var next: Zombie000Base
	var nearest := INF
	var next_distance := INF
	var fallback: Zombie000Base
	var fallback_distance := INF
	for zombie in candidates:
		if not is_instance_valid(zombie) or not can_relay_to(zombie, row, contact.x, source_x):
			continue
		var distance: float = (zombie.global_position.x - contact.x) * forward
		if distance >= next_distance:
			continue
		if distance < fallback_distance:
			fallback = zombie
			fallback_distance = distance
		var hp := zombie.hp_component as HpComponentZombie
		if hp != null and not hp.needs_umbrella_hit():
			continue
		if distance < nearest:
			next = chosen
			next_distance = nearest
			chosen = zombie
			nearest = distance
		elif distance > nearest:
			next = zombie
			next_distance = distance
	# 全部已有足量在途伤害时，仍朝最前方活目标投掷。
	if chosen == null:
		return fallback
	if next != null and _can_finish_with_splash(contact, chosen, next):
		return next
	return chosen


func _can_finish_with_splash(contact: Vector2, front: Zombie000Base, rear: Zombie000Base) -> bool:
	var splash := get_node_or_null("SpatterComponent") as SpatterComponent
	var hp := front.hp_component as HpComponentZombie
	if not splash or not hp or not (front.curr_be_attack_status & splash.can_attack_zombie_status):
		return false
	# 只算这一发的溅射，不借用尚未落地的直击，也不预支灼烧伤害。
	var needed := hp.remaining_pult_hp()
	if needed > splash.range_attack_value.y * UMBRELLA_DAMAGE_MULTIPLIER:
		return false
	var space := front.get_world_2d().direct_space_state
	var impact := _predict_umbrella_impact(space, contact, rear)
	if not impact.is_finite():
		return false
	return splash.predicted_splash_damage(space, impact, rear, front, UMBRELLA_DAMAGE_MULTIPLIER, targets_ground) >= needed


# 以当前受击框预测反弹途中第一次接触，不能只按两只僵尸的脚底间距判定。
func _predict_umbrella_impact(space: PhysicsDirectSpaceState2D, contact: Vector2, rear: Zombie000Base) -> Vector2:
	var aim := get_aim_global_pos(rear)
	var launch := umbrella_launch_speed(contact, aim, parabola_height, speed)
	var peak_time := launch / UMBRELLA_GRAVITY
	var top := contact.y - launch * peak_time * 0.5
	var duration := peak_time + sqrt(maxf(0.0, 2.0 * (aim.y - top) / UMBRELLA_GRAVITY))
	var query := _melon_query()
	var tick := _relay_time_scale / float(Engine.physics_ticks_per_second)
	var previous := contact
	for i in range(1, ceili(duration / tick) + 1):
		var t := minf(i * tick, duration)
		var dt := t - peak_time
		var point := Vector2(lerpf(contact.x, aim.x, t / duration), top + 0.5 * UMBRELLA_GRAVITY * dt * dt)
		var impact := _melon_contact(space, query, previous, point, rear.lane)
		if impact != null:
			return impact.point if impact.target == rear else Vector2.INF
		previous = point
	return Vector2.INF


class MelonContact:
	var target: Zombie000Base
	var point: Vector2


var _melon_sweep: CapsuleShape2D


func _melon_query() -> PhysicsShapeQueryParameters2D:
	var area := $Area2DAttack as Area2D
	var collider := $Area2DAttack/CollisionShape2D as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	if targets_ground:
		if _melon_sweep == null:
			_melon_sweep = CapsuleShape2D.new()
			_melon_sweep.radius = (collider.shape as CircleShape2D).radius
		query.shape = _melon_sweep
	query.collision_mask = area.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return query


# 草坪探路的实际直击与预判共用帧间扫掠，普通关卡按物理帧检查圆形碰撞。
func _melon_contact(space: PhysicsDirectSpaceState2D, query: PhysicsShapeQueryParameters2D,
		start: Vector2, end: Vector2, row: int) -> MelonContact:
	var motion := end - start
	var axis := motion.angle() - PI * 0.5
	var low := 0.0
	var high := 1.0
	var first: Zombie000Base
	for i in range(7 if targets_ground else 1):
		var fraction := 1.0 if i == 0 else (low + high) * 0.5
		if targets_ground:
			_melon_sweep.height = 2.0 * _melon_sweep.radius + motion.length() * fraction
			query.transform = Transform2D(axis, start + motion * (fraction * 0.5))
		else:
			query.transform = Transform2D(0.0, end)
		var hit: Zombie000Base
		for result in space.intersect_shape(query):
			var area := result.collider as Area2D
			var zombie := area.owner as Zombie000Base
			if not zombie or zombie.is_death or zombie.is_hypno or zombie.is_queued_for_deletion():
				continue
			if area.name == &"DebugArea" or area.is_in_group("debug_blue_rect"):
				continue
			if zombie.lane == row and (zombie.curr_be_attack_status & can_attack_zombie_status):
				hit = zombie
				break
		if hit:
			first = hit
			high = fraction
		elif i == 0:
			return null
		else:
			low = fraction
	var contact := MelonContact.new()
	contact.target = first
	contact.point = start + motion * high
	return contact


func _retarget_on_umbrella_bounce() -> void:
	# 手动接力沿用点击时显示的目标，避免蓄力和飞行期间在途伤害变化导致改投。
	var chosen: Zombie000Base
	if is_instance_valid(_aimed_relay_target) and can_relay_to(_aimed_relay_target, lane, global_position.x, _pult_source_x):
		chosen = _aimed_relay_target
	else:
		var candidates: Array = _ground_relay_targets.call() if targets_ground else Global.main_game.zombie_manager.all_zombies_2d[lane]
		chosen = choose_umbrella_target(candidates, lane, global_position, _pult_source_x)
	# 僵王不在普通僵尸行列表中，本行无可攻击僵尸时保留已锁定的僵王。
	if chosen != null or not (is_instance_valid(target_enemy) and target_enemy is ZB000Base and target_enemy._can_receive_damage()):
		target_enemy = chosen
	if target_enemy is Zombie000Base:
		_reserved_hp = target_enemy.hp_component as HpComponentZombie
		if _reserved_hp != null:
			_reserved_damage = attack_value
			_reserved_hp.reserved_umbrella_damage += _reserved_damage
			tree_exiting.connect(_release_umbrella_damage, CONNECT_ONE_SHOT)


func _release_umbrella_damage() -> void:
	if is_instance_valid(_reserved_hp):
		_reserved_hp.reserved_umbrella_damage -= _reserved_damage
	_reserved_hp = null
	_reserved_damage = 0


func _leave_umbrella(boosted: bool) -> void:
	if not _flying_to_umbrella:
		return
	var bounced := boosted and is_instance_valid(_relay_umbrella) and _can_relay_in_lane(_relay_umbrella)
	_relay_umbrella = null
	_flying_to_umbrella = false
	if bounced:
		umbrella_damage_multiplier = UMBRELLA_DAMAGE_MULTIPLIER
		attack_value *= umbrella_damage_multiplier
		damage_boost = DamageBoost.new(
			Global.make_plant_damage_source(Global.PlantType.P038UmbrellaLeaf), 1.0 / umbrella_damage_multiplier)
		_retarget_on_umbrella_bounce()
		_start_umbrella_parabola()
		return
	reset_aim_tracking()
	if is_instance_valid(target_enemy) and not target_enemy.is_death:
		enemy_last_global_pos = get_aim_global_pos(target_enemy)
	_start_relay_arc(enemy_last_global_pos, absf(parabola_height))


func _start_umbrella_parabola() -> void:
	_umbrella_arc_active = true
	# 只提升弹体，地面阴影仍按原行层级绘制。
	_umbrella_saved_body_z = body.z_index
	_umbrella_saved_relative = body.z_as_relative
	_umbrella_body_raised = true
	body.z_as_relative = false
	body.z_index = 3999
	if is_instance_valid(target_enemy):
		enemy_last_global_pos = get_aim_global_pos(target_enemy)
	# 仍以原反弹曲线的起始切线为速度基准，飞行时不再采样贝塞尔曲线。
	start_global_pos = global_position
	current_time = 0.0
	var launch := umbrella_launch_speed(start_global_pos, enemy_last_global_pos, parabola_height, speed)
	_umbrella_peak_time = launch / UMBRELLA_GRAVITY
	_umbrella_vertex.y = start_global_pos.y - launch * _umbrella_peak_time * 0.5
	_update_umbrella_axis(enemy_last_global_pos)


func _update_umbrella_axis(aim: Vector2) -> void:
	# 等高时对称轴在正中，起落高度不同时按上升、下降用时分割水平距离。
	var fall_time := sqrt(maxf(0.0, 2.0 * (aim.y - _umbrella_vertex.y) / UMBRELLA_GRAVITY))
	all_time = _umbrella_peak_time + fall_time
	_umbrella_vertex.x = lerpf(start_global_pos.x, aim.x, _umbrella_peak_time / all_time)


func _restore_umbrella_body_layer() -> void:
	if not _umbrella_body_raised:
		return
	body.z_index = _umbrella_saved_body_z
	body.z_as_relative = _umbrella_saved_relative
	_umbrella_body_raised = false


func _fly_umbrella_parabola(delta: float) -> void:
	if is_instance_valid(target_enemy) and not target_enemy.is_death and not target_enemy.is_queued_for_deletion():
		_update_umbrella_axis(get_aim_global_pos(target_enemy))
	current_time = minf(current_time + delta, all_time)
	# 顶点式的参数表示，竖直起落时也无需除以水平距离。
	var dt: float = current_time - _umbrella_peak_time
	if dt >= 0.0:
		_restore_umbrella_body_layer()
	var vx := (_umbrella_vertex.x - start_global_pos.x) / _umbrella_peak_time
	global_position = _umbrella_vertex + Vector2(vx * dt, 0.5 * UMBRELLA_GRAVITY * dt * dt)
	update_shadow_global_pos()
	if current_time >= all_time:
		attack_once(null)


func _on_area_2d_attack_area_entered(area: Area2D) -> void:
	if targets_ground or is_queued_for_deletion():
		return
	# 接触伞前（包括失去伞后下落时）按普通投掷判定直击。
	if _flying_to_umbrella and not _can_hit_before_umbrella():
		return
	super(area)


## 抛物线子弹的瞄准点（世界坐标）
##
## ⚠️ 默认值是「受击框组件原点上方 20」，而 `hurt_box_component` 的原点其实在僵尸**脚底**
## （= 僵尸节点原点），真正的框是它子节点 `%HurtBoxReal` 里那个往上 offset 过的碰撞形状
## （典型：CollisionShape2D 偏移 (0,-50) + 胶囊高 100，覆盖脚到头整条）。
## 也就是说这个默认点落在**小腿**上 —— 普通抛物线子弹从高处落下，进框顶边就被
## `area_entered` 截停了，所以一直没暴露出来。
## 需要真正瞄头的子弹（水球）覆写本函数。
func get_aim_global_pos(enemy: Character000Base) -> Vector2:
	return default_aim_global_pos(enemy)


static func default_aim_global_pos(enemy: Character000Base) -> Vector2:
	if is_instance_valid(enemy) and is_instance_valid(enemy.hurt_box_component):
		return enemy.hurt_box_component.global_position + Vector2(0, -20)
	if is_instance_valid(enemy):
		return enemy.global_position
	return Vector2.ZERO


## 换目标时重新开始追踪：位移预算归零
## （水球弹射换目标时调用 —— 否则「本发飞了多远」会把上一发的余量带进新目标）
func reset_aim_tracking() -> void:
	curr_diff_x = 0.0
	_last_enemy_box_x = INF


func _fly_lawn_arc(delta: float) -> void:
	if _flying_to_umbrella:
		if is_instance_valid(_relay_umbrella) and _can_relay_in_lane(_relay_umbrella):
			_lawn_arc.aim_at(_umbrella_contact(_relay_umbrella.projectile_head_position()))
		else:
			# 伞换行后保持横向速度，沿原轨迹落回本行。
			_flying_to_umbrella = false
			_relay_umbrella = null
			_lawn_arc.duration = _lawn_arc.time_at_height(global_pos_y_shadow)
	all_time = _lawn_arc.duration
	current_time = minf(current_time + delta * _relay_time_scale, all_time)
	global_position = _lawn_arc.sample(current_time)
	update_shadow_global_pos()
	if current_time >= all_time:
		if _flying_to_umbrella:
			_relay_umbrella.activete_umbrella(true)
			_leave_umbrella(true)
		else:
			attack_once(null)


func _tick_lawn_throw(delta: float) -> void:
	if is_queued_for_deletion():
		return
	_step_start = global_position
	if _umbrella_arc_active:
		_fly_umbrella_parabola(delta * _relay_time_scale)
	else:
		_fly_lawn_arc(delta)
	# 最后一帧已经调用 attack_once，不能在这里重复结算。
	if targets_ground and not is_queued_for_deletion():
		var target := _first_contact()
		if target:
			attack_once(target)


func _first_contact() -> Zombie000Base:
	var hit := _melon_contact(get_world_2d().direct_space_state, _melon_query(), _step_start, global_position, lane)
	if hit == null:
		return null
	global_position = hit.point
	update_shadow_global_pos()
	return hit.target


func _physics_process(delta: float) -> void:
	if targets_ground:
		_tick_lawn_throw(delta)
		return
	if _umbrella_arc_active:
		if not is_queued_for_deletion():
			_fly_umbrella_parabola(delta * _relay_time_scale)
		return
	if _flying_to_umbrella:
		if is_queued_for_deletion():
			return
		_fly_to_umbrella(delta * _relay_time_scale)
		return
	## 若敌人存在且敌人还未死亡,更新其位置
	if is_instance_valid(target_enemy) and not target_enemy.is_death:
		## 累计「敌人自己走了多远」：拿敌人受击框 x 和**上一帧的它自己**比。
		## 🔴 不能拿它和瞄准点（enemy_last_global_pos.x）比：瞄准点可能**有意**偏离
		##    受击框 x（水球弹射的横向修正 AIM_OFFSET_X = -20，补视觉头中心），
		##    那样每帧都会凭空累加 20，十帧就撑爆 max_diff_x，瞄准点被冻在原地不再追人。
		##    口径不变：base 自己的瞄准点 x 和受击框 x 相等，所以其他抛物线子弹行为零变化。
		var box_x: float = target_enemy.hurt_box_component.global_position.x
		if _last_enemy_box_x == INF:
			_last_enemy_box_x = box_x
		curr_diff_x += absf(box_x - _last_enemy_box_x)
		_last_enemy_box_x = box_x
		if curr_diff_x < max_diff_x:
			enemy_last_global_pos = get_aim_global_pos(target_enemy)

	current_time += delta
	var t :float= min(current_time / all_time, 1)
	#prints(current_time, all_time, t )
	## 使用缓动函数来调整时间 t (最后时移动变快)
	var eased_t := eased_time(t)
	## 如果到达最终落点时未命中敌人,攻击空气销毁子弹
	if eased_t >= 1:
		attack_once(null)
		# 落点补判可能已开始下一跳，不能再用旧段的进度推进新曲线。
		if current_time == 0.0:
			return
	## 是否更新弹开曲线
	if not is_bounce_update:
		## 子弹根据贝塞尔曲线的路径更新位置
		var end_control_point := enemy_last_global_pos + NORMAL_END_OFFSET
		global_position = start_global_pos.bezier_interpolate(start_control_point, end_control_point, enemy_last_global_pos, eased_t)
	else:
		## 子弹根据贝塞尔曲线的路径更新位置
		global_position = start_global_pos_on_bounce.bezier_interpolate(start_control_point_on_bounce, end_global_pos_on_bounce, end_global_pos_on_bounce, eased_t)

	update_shadow_global_pos()

	## 移动超过最大距离后销毁，部分子弹有限制
	if global_position.distance_to(start_pos) > max_distance:
		queue_free()

## 攻击一次
func attack_once(enemy:Character000Base):
	_release_umbrella_damage()
	_restore_umbrella_body_layer()
	## 攻击植物时,若周围有叶子保护伞
	if enemy is Plant000Base:
		var all_umbrella_surrounding:Array[Plant000Base] = enemy.plant_cell.get_plant_surrounding(Global.PlantType.P038UmbrellaLeaf)
		if not all_umbrella_surrounding.is_empty():
			for p:Plant038UmbrellaLeaf in all_umbrella_surrounding:
				p.activete_umbrella()
			be_umbrella_bounce()
			return
	super(enemy)


## 控制影子位置
func update_shadow_global_pos():
	if is_have_slope:
		update_global_pos_y_shadow_on_have_slope()

	bullet_shadow.global_position.y = global_pos_y_shadow

## 场景有斜坡时更新默认影子y值
func update_global_pos_y_shadow_on_have_slope():
	## 获取相对斜坡的位置
	var slope_y = Global.main_game.main_game_slope.get_all_slope_y(global_position.x)
	global_pos_y_shadow = Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y + slope_y


## 自定义的缓动函数，分段加速,抛物线移动到最后时加速
func eased_time(t: float) -> float:
	if t > 0.5:
		if (t-0.5) * 1.2 + 0.5 > 0.6:
			if ((t-0.5) * 1.2 + 0.5 - 0.6) * 1.3 + 0.6 > 0.9:
				return (((t-0.5) * 1.2 + 0.5 - 0.6) * 1.3 + 0.6 - 0.9) * 2 + 0.9
			return ((t-0.5) * 1.2 + 0.5 - 0.6) * 1.3 + 0.6
		return (t-0.5) * 1.2 + 0.5
	else:
		return t


## 抛物线子弹先对Norm进行攻击
func get_first_be_hit_plant_in_cell(plant:Plant000Base)->Plant000Base:
	## shell
	if is_instance_valid(plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]):
		return plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]
	elif is_instance_valid(plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]):
		return plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]
	elif is_instance_valid(plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]):
		return plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	else:
		printerr("当前植物格子没有检测到可以攻击的植物")
		return null

## 被保护伞弹开,更新移动贝塞尔曲线
func be_umbrella_bounce():
	if not is_bounce:
		z_index = 3999
		is_bounce = true
		## 被弹开之后,删除子弹碰撞器
		area_2d_attack.queue_free()

		#await get_tree().create_timer(0.1).timeout
		is_bounce_update = true
		## 原本的终点和起点的差值
		var ori_diff = enemy_last_global_pos - start_global_pos
		## 被弹开后更新起点.终点,控制点位置
		start_global_pos_on_bounce = global_position
		end_global_pos_on_bounce = enemy_last_global_pos + ori_diff/2
		# 计算贝塞尔曲线的控制点，确保曲线的最高点位于中间
		start_control_point_on_bounce = Vector2(
			(start_global_pos_on_bounce.x + end_global_pos_on_bounce.x) / 2,
			# 确保最高点在路径的中间，调节 y 坐标来控制弯曲程度
			min(start_global_pos_on_bounce.y, end_global_pos_on_bounce.y) + parabola_height / 2
		)

		current_time = 0
		all_time = (start_control_point_on_bounce.distance_to(start_global_pos_on_bounce) + start_control_point_on_bounce.distance_to(end_global_pos_on_bounce)) / speed
