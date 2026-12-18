extends Bullet000Base
class_name BulletLinear000Base
## 直线移动子弹基类

const StormMark := preload("res://scripts/fx/storm_charge.gd")
const FIELD_RADIUS := 46.0
const TURN_LENGTH := 12.0
const TURN_ANGLE := PI / 9.0
var _storm_sign := 0
var _deflected := false
var _flight_velocity := Vector2.ZERO
var _turn_left := 0.0
var _last_crossed_id := 0
var _approaching: Dictionary[int, bool] = {}


func inherit_storm_charge(plant: Plant000Base) -> void:
	if bullet_type not in [Global.BulletType.Bullet001Pea, Global.BulletType.Bullet002PeaSnow,
			Global.BulletType.Bullet006PeaFire, Global.BulletType.Bullet018ElectricPea, Global.BulletType.Bullet019WaterPea]:
		return
	var mark := plant.get_node_or_null("StormCharge") as StormMark
	if mark != null and mark.polarity != 0:
		_set_storm_sign(mark.polarity)


func _set_storm_sign(value: int) -> void:
	_storm_sign = value
	var mark := StormMark.new()
	mark.on_projectile = true
	mark.position = Vector2.UP * 17.0
	mark.refresh(value)
	add_child(mark)


func copy_storm_flight(source: BulletLinear000Base) -> void:
	if source._storm_sign == 0:
		return
	_set_storm_sign(source._storm_sign)
	_deflected = source._deflected
	_flight_velocity = source._flight_velocity
	_turn_left = source._turn_left
	_last_crossed_id = source._last_crossed_id
	_approaching = source._approaching.duplicate()


# 只在圆心跨过 U 形口中线时触发，越过中线后不再持续施力。
func _field_entry_time(magnets: Array[Node], velocity: Vector2, dt: float) -> float:
	var axis := direction.normalized()
	var forward_speed := velocity.dot(axis)
	if forward_speed <= 0.0:
		return INF
	var earliest := INF
	var crossed_id := 0
	for node in magnets:
		var magnet := node as Plant032MagnetShroom
		if not is_instance_valid(magnet) or magnet.lane != lane or magnet.is_death:
			continue
		var id := magnet.get_instance_id()
		if id == _last_crossed_id:
			continue
		if not magnet.magnet_component.is_enabling or magnet.is_queued_for_deletion() \
				or not is_instance_valid(magnet.plant_cell) or not magnet.is_visible_in_tree():
			_approaching.erase(id)
			continue
		# 以 U 形开口的中线为入口，反向射击时左右镜像。
		var offset := global_position - magnet.get_pole_gap_center()
		var forward := offset.dot(axis)
		# 头部动画也会移动虚线，记录上一小步是否还在迎面一侧。
		var was_before := _approaching.has(id)
		if forward < 0.0:
			_approaching[id] = true
		else:
			_approaching.erase(id)
			if forward > 0.0 and not was_before:
				continue
		var crossing := maxf(0.0, -forward / forward_speed)
		if crossing <= dt and crossing < earliest and absf((offset + velocity * crossing).cross(axis)) <= FIELD_RADIUS:
			earliest = crossing
			crossed_id = id
	if earliest != INF:
		_last_crossed_id = crossed_id
		_approaching.erase(crossed_id)
	return earliest


func _advance_charged_pea(delta: float) -> void:
	var magnets := get_tree().get_nodes_in_group(&"storm_magnets")
	var game := Global.main_game
	if not is_instance_valid(game) or lane < 0 or lane >= game.zombie_manager.all_zombie_rows.size():
		position += direction * speed * delta
		return
	var floor_y: float = game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
	var steps := maxi(1, ceili(delta * 120.0))
	var dt := delta / steps
	for i in steps:
		var velocity := _flight_velocity if _deflected else direction * speed
		var remaining := dt
		if _turn_left <= 0.0:
			var entry := _field_entry_time(magnets, velocity, dt)
			if entry != INF:
				position += velocity * entry
				remaining -= entry
				_turn_left = TURN_LENGTH
				_deflected = true
		if _turn_left > 0.0 and velocity.length_squared() > 0.0:
			# 仅在入口短弧内平滑转向，剩余时间沿出口切线直飞。
			var distance := minf(_turn_left, velocity.length() * remaining)
			var turn_dt := distance / velocity.length()
			var t0 := 1.0 - _turn_left / TURN_LENGTH
			_turn_left -= distance
			var t1 := 1.0 - _turn_left / TURN_LENGTH
			var angle := -_storm_sign * TURN_ANGLE * (smoothstep(0.0, 1.0, t1) - smoothstep(0.0, 1.0, t0))
			position += velocity.rotated(angle * 0.5) * turn_dt
			velocity = velocity.rotated(angle)
			_flight_velocity = velocity
			remaining -= turn_dt
		position += velocity * remaining
		if not _deflected:
			continue
		var ground := floor_y
		if is_instance_valid(game.main_game_slope):
			ground += game.main_game_slope.get_all_slope_y(global_position.x)
		bullet_shadow.global_position.y = ground
		if global_position.y >= ground:
			global_position.y = ground
			attack_once(null)
			queue_free()
			return


## 对僵尸敌人造成伤害,直线类子弹重写
func _attack_zombie(zombie:Zombie000Base):
	## 从后面攻击僵尸的子弹，正常伤害类型子弹攻击类型修改为真实
	if direction.x < 0 and bullet_mode == Global.AttackMode.Norm:
		## 攻击敌人
		zombie.be_attacked_bullet(attack_value, Global.AttackMode.Real, true, trigger_be_attack_sfx, damage_element)
	else:
		## 攻击敌人
		zombie.be_attacked_bullet(attack_value, bullet_mode, true, trigger_be_attack_sfx, damage_element)


func _physics_process(delta: float) -> void:
	if _storm_sign == 0:
		position += direction * speed * delta
	else:
		_advance_charged_pea(delta)

	## 移动超过最大距离后销毁，部分子弹有限制
	if global_position.distance_to(start_pos) > max_distance:
		queue_free()

## 改变y位置(三线调用)
func change_y(target_y:float):
	var tween = create_tween()
	var start_y = global_position.y
	tween.tween_method(func(y):
		global_position.y = y,
		start_y,
		target_y,
		0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

## 子弹与敌人碰撞,直线子弹检测是否有斜面,判断是否与斜面碰撞
func _on_area_2d_attack_area_entered(area: Area2D) -> void:
	## 线性子弹判断是否攻击到斜坡,非穿透子弹
	if area.owner is Slope:
		#if bullet_mode != Global.AttackMode.Penetration:
		var slope:Slope = area.owner
		## 如果方向与斜面法向量夹角小于90度
		if direction.dot(slope.normal_vector_slope) < 0:
			attack_once(null)
		return
	if area.owner is Character000Base:
		#print("碰撞到角色")
		super(area)

## 直线子弹先对壳类进行攻击
func get_first_be_hit_plant_in_cell(plant:Plant000Base)->Plant000Base:
	## shell
	if is_instance_valid(plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]):
		return plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]
	elif is_instance_valid(plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]):
		return plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]
	elif is_instance_valid(plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]):
		return plant.plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	else:
		printerr("当前植物格子没有检测到可以攻击的植物")
		return null
