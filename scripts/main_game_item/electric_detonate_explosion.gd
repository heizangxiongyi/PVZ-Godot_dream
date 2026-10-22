@tool
extends Node2D
class_name ElectricDetonateExplosion

## 电火点爆的爆炸特效：动画和音效都播完后自动消失
@onready var explosion_sprite: AnimatedSprite2D = $ExplosionSprite
@onready var explosion_sfx: AudioStreamPlayer = $ExplosionSfx

var animation_done := false
var sound_done := false

## 是否播放爆炸音效
## 脉冲黄桃一次要炸一片，每具僵尸身上都放一个，全播会糊成噪音，
## 所以只有中心那一个开声音，其余实例置 false
@export var play_sound := true

func _ready() -> void:
	explosion_sprite.animation_finished.connect(_on_animation_finished)
	explosion_sprite.play("default")
	if not play_sound:
		# 静音实例：音效节点直接扔掉，同时把 sound_done 置真，
		# 否则 _try_free() 会一直等一个永远不会来的 finished
		sound_done = true
		if is_instance_valid(explosion_sfx):
			explosion_sfx.queue_free()
		return
	explosion_sfx.finished.connect(_on_sfx_finished)
	explosion_sfx.bus = AudioServer.get_bus_name(SoundManagerClass.Bus.SFX)
	# 音调调尖锐一些
	explosion_sfx.pitch_scale = 2.0
	explosion_sfx.play()

func _on_animation_finished() -> void:
	if Engine.is_editor_hint():
		return
	animation_done = true
	# 动画播完立刻隐藏贴图，避免定格在最后一帧；音效继续放完
	explosion_sprite.visible = false
	_try_free()

func _on_sfx_finished() -> void:
	if Engine.is_editor_hint():
		return
	sound_done = true
	_try_free()

func _try_free() -> void:
	if animation_done and sound_done:
		queue_free()
