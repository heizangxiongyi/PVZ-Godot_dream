@tool
extends BulletLinear000Base
class_name Bullet018ElectricPea

## 击中音效升调倍率，越大越尖锐
@export var hit_sfx_pitch: float = 5.0

## 击中音效音量倍率，默认 2 倍（约 +6dB）
@export var hit_sfx_volume: float = 2.5

## 麻痹持续时间（瞬时控制，不附着元素）
@export var paralyze_time: float = 0.41

## 水+电导电反应的链式跳数。电豌豆削弱为 3 跳（脉冲黄桃仍是 5 跳）
@export var max_chain_jump: int = 3

## 四段电弧按对角分成两组：1&3 同步，2&4 同步，两组之间错开相位
const ARC_PAIR_A: Array[String] = ["003", "Body/BulletBody/001"]
const ARC_PAIR_B: Array[String] = ["004", "Body/BulletBody/002"]

## 第二组相对第一组错开的帧数（8 帧动画，4 = 半圈）
@export var arc_stagger_frames: int = 4

func _ready() -> void:
	super()
	damage_element = Global.E_DamageElement.Electric
	_stagger_arc_pairs()

func _stagger_arc_pairs() -> void:
	_set_arc_start_frame(ARC_PAIR_A, 0)
	_set_arc_start_frame(ARC_PAIR_B, arc_stagger_frames)

func _set_arc_start_frame(paths: Array[String], start_frame: int) -> void:
	for path in paths:
		var arc := get_node_or_null(path) as AnimatedSprite2D
		if arc == null or arc.sprite_frames == null:
			continue
		var frame_count := arc.sprite_frames.get_frame_count("default")
		if frame_count <= 0:
			continue
		# 编辑器里 autoplay 不会自动生效，这里手动开启播放，并先于设帧，保证错开
		arc.play("default")
		arc.frame = start_frame % frame_count
		arc.frame_progress = 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	super(delta)

const PEA_SPLAT_SFX := [
	preload("res://assets/audio/SFX/bullet/splat1.ogg"),
	preload("res://assets/audio/SFX/bullet/splat2.ogg"),
	preload("res://assets/audio/SFX/bullet/splat3.ogg"),
]

## 命中时用升高音调的原版豌豆溅射音效，听感更尖锐
func attack_once(enemy: Character000Base):
	super(enemy)
	var player: AudioStreamPlayer = SoundManager.play_sfx_with_pool(PEA_SPLAT_SFX.pick_random())
	if is_instance_valid(player):
		player.pitch_scale = hit_sfx_pitch
		player.volume_db = linear_to_db(hit_sfx_volume)
	if enemy is Character000Base:
		## super() 里基类的 push/pop 已经走完，之后这几笔结算全在空上下文里，
		## 不自己标来源会一律记成「其他」。整块包住：
		## 火电引爆、水点范围电击、电链首跳都算这发电豌豆的
		## （电链后续跳靠 conduct_electric_chain 自己在入口留的来源，这里管不到）
		var prev_source := Global.push_damage_source(damage_source)
		enemy.be_paralyze(paralyze_time)
		## 电+火点爆：命中灼烧僵尸时引爆火苗，周围僵尸吃小范围爆炸
		if enemy.is_burn() and enemy is Zombie000Base:
			Global.main_game.zombie_manager.electric_detonate_burn(enemy)
		## 水+电导电反应：命中湿身僵尸时链式传导
		if enemy.is_wet():
			## 命中瞬间同格湿身僵尸也一起吃范围电击（不重复电目标自己）
			var already_hit: Array = []
			if enemy is Zombie000Base:
				already_hit = Global.main_game.zombie_manager.electric_aoe_hit(enemy.global_position, attack_value, paralyze_time, enemy)
			## 末位传 max_chain_jump：电豌豆只跳 3 次（脉冲黄桃不传，走默认 5 次）
			Global.main_game.zombie_manager.conduct_electric_chain(enemy, attack_value, paralyze_time, hit_sfx_pitch, hit_sfx_volume, already_hit, max_chain_jump)
		Global.pop_damage_source(prev_source)
