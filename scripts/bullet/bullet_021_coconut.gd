extends BulletLinear000Base

@export var outer_damage := 600
@export var show_damage_bounds := false

func attack_once(enemy: Character000Base):
	if is_queued_for_deletion():
		return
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
	for area in zone.get_overlapping_areas():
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
