extends Plant000Base

@onready var attack: AttackComponentAnimOnly = $AttackComponent

func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(attack.owner_update_speed)
	attack.signal_attack_anim.connect($AnimComponent.fire)
	$AnimComponent.launch.connect(_launch)

func _launch():
	if is_death or not is_instance_valid(Global.main_game):
		return
	var bullets: Node2D = Global.main_game.bullets
	var ball: Bullet000Base = Global.get_bullet_scenes(Global.BulletType.Bullet021Coconut).instantiate()
	ball.init_bullet({
		Bullet000Base.E_InitParasAttr.BulletLane: lane,
		Bullet000Base.E_InitParasAttr.Position: bullets.to_local($Body/BodyCorrect/Marker2DBullet.global_position),
		Bullet000Base.E_InitParasAttr.Direction: Vector2(direction_x_root,0)
	})
	ball.damage_source = Global.make_plant_damage_source(plant_type)
	bullets.add_child(ball)
	SoundManager.play_character_SFX(&"Throw")
