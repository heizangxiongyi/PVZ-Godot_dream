@tool
extends BulletLinear000Base
class_name Bullet018ElectricPea

@onready var electric_ring: Node2D = $ElectricRing

## 闪电圈每秒旋转弧度，正数 = 顺时针
@export var rotate_speed: float = 1.5

## 击中音效升调倍率，越大越尖锐
@export var hit_sfx_pitch: float = 5.0

## 击中音效音量倍率，默认 2 倍（约 +6dB）
@export var hit_sfx_volume: float = 2.5

## 麻痹持续时间（瞬时控制，不附着元素）
@export var paralyze_time: float = 0.41

const PEA_SPLAT_SFX := [
	preload("res://assets/audio/SFX/bullet/splat1.ogg"),
	preload("res://assets/audio/SFX/bullet/splat2.ogg"),
	preload("res://assets/audio/SFX/bullet/splat3.ogg"),
]

func _process(delta: float) -> void:
	electric_ring.rotation += rotate_speed * delta

## 编辑器里只预览旋转，不飞行；游戏里才调用父类移动逻辑
func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	super(delta)

## 命中时用升高音调的原版豌豆溅射音效，听感更尖锐
func attack_once(enemy: Character000Base):
	super(enemy)
	var player: AudioStreamPlayer = SoundManager.play_sfx_with_pool(PEA_SPLAT_SFX.pick_random())
	if is_instance_valid(player):
		player.pitch_scale = hit_sfx_pitch
		player.volume_db = linear_to_db(hit_sfx_volume)
	if enemy is Character000Base:
		enemy.be_paralyze(paralyze_time)
