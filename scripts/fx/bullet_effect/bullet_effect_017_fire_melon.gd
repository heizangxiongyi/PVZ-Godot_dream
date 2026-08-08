extends BulletEffect000Base
class_name BulletEffect017FireMelon
## 火西瓜子弹命中特效：爆炸粒子 + 火焰动画

@onready var all_particles_2d: Node2D = $AllParticles2D
@onready var hit_flame: AnimatedSprite2D = $HitFlame

func _ready():
	## 防止场景里带了 autoplay，子弹一生成就播特效
	hit_flame.stop()
	hit_flame.visible = false

func activate_bullet_effect():
	super()
	visible = true
	for gpu_particles_2d in all_particles_2d.get_children():
		gpu_particles_2d.emitting = true
	hit_flame.visible = true
	hit_flame.frame = 0
	hit_flame.play()
	await hit_flame.animation_finished
	await get_tree().create_timer(0.3).timeout
	queue_free()
