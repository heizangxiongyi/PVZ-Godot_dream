extends BulletEffect000Base
class_name BulletEffect019WaterPea

@onready var splash_anim: AnimatedSprite2D = $SplashAnim

func activate_bullet_effect():
	super()
	visible = true
	splash_anim.play(&"default")
	await splash_anim.animation_finished
	queue_free()
