extends Node2D
class_name Splash

## 是否播放自带的落水音效
## 冰雹落水保持 true；琼浆玉露水球已经有自己的落地声，传 false 避免两声叠在一起
@export var play_sound: bool = true

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# 水花z轴拉高，显示在植物上方
	z_index = 500
	# 水花
	if play_sound:
		SoundManager.play_other_SFX("zombie_entering_water")
	var splash_anim:AnimationPlayer = get_node("AnimLib")
	splash_anim.play("ALL_ANIMS")
	await splash_anim.animation_finished
	queue_free()
