extends Plant000Base

const CoconutBall := preload("res://scripts/bullet/bullet_021_coconut.gd")

func ready_norm_signal_connect():
	super()
	$Body/Area2DMouse.add_child(preload("res://scripts/character/components/cannon_cursor.gd").new(_can_fire))
	$Body/Area2DMouse.input_event.connect(_on_cannon_click)
	$AnimComponent.launch.connect(_launch)

func _on_cannon_click(_viewport: Node, event: InputEvent, _shape_idx: int):
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if _can_fire():
		$AnimComponent.fire()

func _can_fire() -> bool:
	if get_tree().paused or is_death or is_sleeping or not is_instance_valid(Global.main_game):
		return false
	var hand: HandManager = Global.main_game.hand_manager
	if is_instance_valid(hand) and hand.curr_hm_status != HandManager.E_HandManagerStatus.Null:
		return false
	return $AnimComponent.can_fire()

func _launch():
	if is_death or not is_instance_valid(Global.main_game):
		return
	var bullets: Node2D = Global.main_game.bullets
	var ball: CoconutBall = Global.get_bullet_scenes(Global.BulletType.Bullet021Coconut).instantiate()
	var cell_size := plant_cell.size if is_instance_valid(plant_cell) else Vector2(80, 100)
	ball.configure_blast_zones(cell_size, Vector2(cell_size.x / 100.0, 1.0))
	ball.init_bullet({
		Bullet000Base.E_InitParasAttr.BulletLane: lane,
		Bullet000Base.E_InitParasAttr.Position: bullets.to_local($Body/BodyCorrect/Marker2DBullet.global_position),
		Bullet000Base.E_InitParasAttr.Direction: Vector2(direction_x_root,0)
	})
	ball.damage_source = Global.make_plant_damage_source(plant_type)
	bullets.add_child(ball)
	SoundManager.play_character_SFX(&"Throw")
