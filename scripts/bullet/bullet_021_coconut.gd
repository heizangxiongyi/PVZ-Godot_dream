extends BulletLinear000Base

func attack_once(enemy: Character000Base):
	if is_queued_for_deletion():
		return
	super(enemy)
	if not is_queued_for_deletion():
		return
	var previous := Global.push_damage_source(damage_source)
	$SpatterComponent.spatter_all_area_zombie(enemy, lane)
	Global.pop_damage_source(previous)
	var burst := AnimatedSprite2D.new()
	burst.sprite_frames = preload("res://assets/reanim/椰子加农炮/parts.tres")
	burst.scale = Vector2.ONE * 0.55
	burst.position = position + Vector2.DOWN * 10.0
	# 爆炸光环中心在原图第 293 像素，对齐命中点下方 10 像素。
	burst.offset.y = 417.0 / 2.0 - 293.0
	burst.z_index = z_index + 1
	get_parent().add_child(burst)
	_show_spatter_bounds(burst)
	burst.animation_finished.connect(burst.queue_free)
	burst.play(&"boom")


func _show_spatter_bounds(burst: AnimatedSprite2D) -> void:
	var collider: CollisionShape2D = $SpatterComponent/Area2DSpatter/CollisionShape2D
	var bounds := collider.shape.get_rect()
	var outline := Line2D.new()
	outline.name = "CoconutSpatterBounds"
	outline.points = PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y),
		bounds.end, Vector2(bounds.position.x, bounds.end.y)
	])
	outline.closed = true
	outline.width = 3.0
	outline.default_color = Color("#0984ff")
	outline.antialiased = true
	outline.z_index = 1
	# 跟随爆炸一起销毁，但使用判定区的坐标，避开特效的缩放和偏移。
	burst.add_child(outline)
	outline.global_transform = collider.global_transform
