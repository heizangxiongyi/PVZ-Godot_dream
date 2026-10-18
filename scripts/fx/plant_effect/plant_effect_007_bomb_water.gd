extends BombEffectBase
class_name BombEffectWater

## 琼浆玉露爆炸特效：水花溅射 + 水珠四散
## 主体用 splash1~4 对齐后的 4 帧序列逐帧播放
## 刻意不做白浪花，地面也不留水渍残留

const ANIM_BURST: StringName = &"burst"
const FADE_DURATION: float = 0.16

@onready var splash: AnimatedSprite2D = $Splash
@onready var drops: GPUParticles2D = $Drops
@onready var mist: GPUParticles2D = $Mist


func activate_bomb_effect() -> void:
	super()
	splash.play(ANIM_BURST)
	drops.emitting = true
	mist.emitting = true
	_play_out()


## 水花播完最后一帧后整体淡出，淡出结束即销毁
func _play_out() -> void:
	await splash.animation_finished
	if not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.tween_property(splash, "modulate:a", 0.0, FADE_DURATION)
	await tween.finished
	if is_inside_tree():
		queue_free()
