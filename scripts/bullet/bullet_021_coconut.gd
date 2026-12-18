extends BulletLinear000Base

@export var outer_damage := 600
@export var show_damage_bounds := false

# 草坪探路的指定引爆位置。普通关卡仍由直线子弹组件处理。
var lawn_end_x := INF
var _sweep: CapsuleShape2D

class Impact:
	var point: Vector2
	var target: Zombie000Base


# 普通关卡、草坪探路实弹和预瞄共用，独立创建形状，避免修改共享资源。
func configure_blast_zones(cell_size: Vector2, inner_scale := Vector2.ONE) -> void:
	var outer := get_node("outer/CollisionShape2D") as CollisionShape2D
	var bounds := RectangleShape2D.new()
	bounds.size = cell_size * 3.0
	outer.shape = bounds
	outer.position = Vector2.ZERO
	var inner := get_node("inner/CollisionShape2D") as CollisionShape2D
	# 保留内圈原来的左边缘和高度，仅将右边缘延伸到外圈右边缘。
	var inner_bounds := inner.shape.duplicate() as RectangleShape2D
	inner_bounds.size *= inner_scale
	var extension := (bounds.size.x - inner_bounds.size.x) * 0.5
	inner_bounds.size.x += extension
	inner.shape = inner_bounds
	inner.position = Vector2(extension * 0.5, 0.0)


func _body_center(enemy: Zombie000Base, fallback: Vector2) -> Vector2:
	var real := enemy.hurt_box_component.hurt_box_real
	var body_shape := real.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if is_instance_valid(body_shape) and body_shape.shape != null:
		return body_shape.to_global(body_shape.shape.get_rect().get_center())
	return fallback


func lawn_impact(space: PhysicsDirectSpaceState2D, origin: Vector2, end: Vector2, row: int) -> Impact:
	var hit := Impact.new()
	hit.point = end
	if _sweep == null:
		_sweep = CapsuleShape2D.new()
		_sweep.radius = ($Area2DAttack/CollisionShape2D.shape as CircleShape2D).radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _sweep
	query.collision_mask = $Area2DAttack.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	# 预览和实际飞行都沿整段路径寻找最早接触的受击框。
	var left := 0.0
	var right := 1.0
	for i in range(14):
		var t := right if i == 0 else (left + right) * 0.5
		var tip := origin.lerp(end, t)
		_sweep.height = _sweep.radius * 2.0 + origin.distance_to(tip)
		query.transform = Transform2D(PI * 0.5, origin.lerp(tip, 0.5))
		var found := false
		for result in space.intersect_shape(query):
			var area := result.collider as Area2D
			var z := area.owner as Zombie000Base
			if not z or z.lane != row or z.is_death or z.is_hypno or z.is_queued_for_deletion():
				continue
			if area.name == &"DebugArea" or area.is_in_group(&"debug_blue_rect") or not (z.curr_be_attack_status & can_attack_zombie_status):
				continue
			hit.target = z
			hit.point = tip
			found = true
			break
		if found:
			right = t
		elif i == 0:
			break
		else:
			left = t
	# 接触点只用于确定首个目标；预瞄和实弹都对准身体中心，纵向仍对齐草坪行。
	if is_instance_valid(hit.target):
		hit.point.x = _body_center(hit.target, hit.point).x
	return hit


func _physics_process(delta: float) -> void:
	if not is_finite(lawn_end_x):
		super(delta)
		return
	if is_queued_for_deletion():
		return
	var next := Vector2(move_toward(global_position.x, lawn_end_x, speed * delta), global_position.y)
	var hit := lawn_impact(get_world_2d().direct_space_state, global_position, next, lane)
	global_position = hit.point
	if hit.target != null or next.x == lawn_end_x:
		attack_once(hit.target)


func _on_area_2d_attack_area_entered(area: Area2D) -> void:
	if not is_finite(lawn_end_x):
		super(area)


func _zone_areas(zone: Area2D) -> Array[Area2D]:
	# 此帧才移到爆点，重叠列表还是上一帧的，直接查当前矩形。
	var collider := zone.get_node("CollisionShape2D") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	query.transform = collider.global_transform
	query.collision_mask = zone.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var areas: Array[Area2D] = []
	var limit := 32 if is_finite(lawn_end_x) else 256
	for result in get_world_2d().direct_space_state.intersect_shape(query, limit):
		areas.append(result.collider)
	return areas


func attack_once(enemy: Character000Base):
	if is_queued_for_deletion():
		return
	# 直击可能击杀目标，在结算前取身体受击框中心，不使用防具或接触点。
	if not is_finite(lawn_end_x) and enemy is Zombie000Base:
		global_position = _body_center(enemy, global_position)
	super(enemy)
	if not is_queued_for_deletion():
		return
	# 直击已由基类结算。先收集内圈，同一目标的身体和防具只计一次。
	var hits := {}
	_collect_hits($inner, enemy, attack_value, 0, hits)
	_collect_hits($outer, enemy, outer_damage, 1, hits)
	var previous := Global.push_damage_source(damage_source)
	for target in hits:
		if is_instance_valid(target) and not target.is_death:
			target.be_attacked_bullet(hits[target], bullet_mode, true, false, damage_element)
	Global.pop_damage_source(previous)

	var burst := AnimatedSprite2D.new()
	burst.sprite_frames = preload("res://assets/reanim/椰子加农炮/parts.tres")
	burst.scale = Vector2.ONE * 0.55
	burst.position = position + Vector2.DOWN * 10.0
	burst.offset.y = 417.0 / 2.0 - 293.0
	burst.z_index = z_index + 1
	get_parent().add_child(burst)
	if show_damage_bounds:
		_draw_bounds(burst, $outer/CollisionShape2D, Color("#0984ff"))
		_draw_bounds(burst, $inner/CollisionShape2D, Color("#ff4438"))
	burst.animation_finished.connect(burst.queue_free)
	burst.play(&"boom")


func _collect_hits(zone: Area2D, direct: Character000Base, damage: int, rows: int, hits: Dictionary):
	for area in _zone_areas(zone):
		if area.name == &"DebugArea" or area.is_in_group(&"debug_blue_rect"):
			continue
		var target := area.owner as Character000Base
		if not target or target == direct or hits.has(target) or target.is_death:
			continue
		if target is ZB000Base:
			if not target._can_receive_damage():
				continue
		elif target is Zombie000Base:
			if absi(target.lane - lane) > rows or not (target.curr_be_attack_status & can_attack_zombie_status):
				continue
		else:
			continue
		hits[target] = damage


func _draw_bounds(burst: AnimatedSprite2D, collider: CollisionShape2D, color: Color):
	var bounds := collider.shape.get_rect()
	var outline := Line2D.new()
	outline.points = PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)
	])
	outline.closed = true
	outline.width = 3.0
	outline.default_color = color
	outline.antialiased = true
	outline.z_index = 55
	burst.add_child(outline)
	outline.global_transform = collider.global_transform
