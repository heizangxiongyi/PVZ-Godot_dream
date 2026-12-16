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
	burst.sprite_frames = preload("res://assets/reanim/CoconutCannon/parts.tres")
	burst.scale = Vector2.ONE * 0.55
	burst.position = position
	burst.z_index = z_index + 1
	get_parent().add_child(burst)
	burst.animation_finished.connect(burst.queue_free)
	burst.play(&"boom")
