extends Bullet000ParabolaBase
class_name Bullet012Melon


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


@onready var spatter_component: SpatterComponent = $SpatterComponent

var _step_start: Vector2
var _lawn_arc: LawnArc


func _ready() -> void:
	super()
	if targets_ground:
		start_global_pos = global_position
		var aim := _umbrella_contact(_relay_umbrella.projectile_head_position()) if _flying_to_umbrella else enemy_last_global_pos
		_lawn_arc = LawnArc.new(start_global_pos, aim)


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


func _physics_process(delta: float) -> void:
	if not targets_ground:
		super(delta)
		return
	if is_queued_for_deletion():
		return
	_step_start = global_position
	if _umbrella_arc_active:
		super(delta)
	else:
		_fly_lawn_arc(delta)
	# 最后一帧已经调用 attack_once，不能在这里重复结算。
	if not is_queued_for_deletion():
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


func attack_once(enemy:Character000Base):
	if targets_ground and enemy == null:
		enemy = _first_contact()
	super(enemy)
	## 溅射在 super() 之后才结算，那时基类 push/pop 已退出，不自己标来源会记成「其他」
	var prev_source := Global.push_damage_source(damage_source)
	if targets_ground:
		var splash := _hit_areas(_area_query(spatter_component.area_2d_spatter), spatter_component.spatter_lane_up_down)
		spatter_component.spatter_areas(splash, enemy, lane, umbrella_damage_multiplier)
	else:
		spatter_component.spatter_all_area_zombie(enemy, lane, umbrella_damage_multiplier)
	Global.pop_damage_source(prev_source)


func _area_query(area: Area2D) -> PhysicsShapeQueryParameters2D:
	var shape := area.get_node("CollisionShape2D") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = area.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return query


func _hit_areas(query: PhysicsShapeQueryParameters2D, lane_radius: int) -> Array[Area2D]:
	var hits: Array[Area2D] = []
	for result in get_world_2d().direct_space_state.intersect_shape(query):
		var hit := result.collider as Area2D
		var zombie := hit.owner as Zombie000Base
		if not zombie or zombie.is_death or zombie.is_queued_for_deletion() or zombie.is_hypno:
			continue
		if hit.name == &"DebugArea" or hit.is_in_group("debug_blue_rect"):
			continue
		# 直击限本行，溅射沿用配置的行范围。
		if lane_radius < 0 or absi(zombie.lane - lane) <= lane_radius:
			hits.append(hit)
	return hits
