extends BulletLinear000Base
class_name Bullet018ElectricPea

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

## 命中时用升高音调的原版豌豆溅射音效，听感更尖锐
func attack_once(enemy: Character000Base):
	super(enemy)
	var player: AudioStreamPlayer = SoundManager.play_sfx_with_pool(PEA_SPLAT_SFX.pick_random())
	if is_instance_valid(player):
		player.pitch_scale = hit_sfx_pitch
		player.volume_db = linear_to_db(hit_sfx_volume)
	if enemy is Character000Base:
		enemy.be_paralyze(paralyze_time)
		## 水+电导电反应：命中湿身僵尸时链式传导
		if enemy.is_wet():
			Global.main_game.zombie_manager.conduct_electric_chain(enemy, attack_value, paralyze_time, hit_sfx_pitch, hit_sfx_volume)
