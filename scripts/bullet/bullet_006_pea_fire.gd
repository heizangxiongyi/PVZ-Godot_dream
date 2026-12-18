extends BulletLinear000Base
class_name Bullet006PeaFire

@onready var anim_lib: AnimationPlayer = $Body/AnimLib
@onready var spatter_component: SpatterComponent = $SpatterComponent

## 击中音效音量倍率，默认 2 倍（约 +6dB）
@export var hit_sfx_volume: float = 4.0
## 灼烧持续时间
@export var burn_time: float = 3.0

const FIRE_PEA_SFX := preload("res://assets/audio/SFX/bullet/firepea.ogg")

func _ready() -> void:
	super()
	damage_element = Global.E_DamageElement.Fire
	spatter_component.damage_element = damage_element
	anim_lib.play(&"ALL_ANIMS")

## 攻击一次
func attack_once(enemy:Character000Base):
	super(enemy)
	var player: AudioStreamPlayer = SoundManager.play_sfx_with_pool(FIRE_PEA_SFX)
	if is_instance_valid(player):
		player.volume_db = linear_to_db(hit_sfx_volume)
	## enemy 可能为 null：直线子弹撞到斜坡时走的是 attack_once(null)
	## （见 bullet_000_linear_base.gd:42），那是「子弹消失」而不是「打中敌人」。
	## 这时只做溅射，不能再对 null 调 cancel_ice / be_burn —— 那会报
	## 「Nonexistent function 'cancel_ice' in base 'Nil'」
	if enemy != null:
		enemy.cancel_ice()
		enemy.be_burn(burn_time, true)
		enemy.cancel_wet()
	## 溅射在 super() 之后才结算，那时基类 push/pop 已退出，不自己标来源会记成「其他」
	# 普通豌豆没有溅射。只有火炬点燃的火球才把整段溅射记为增伤。
	var splash_boost: DamageBoost
	if damage_boost != null:
		splash_boost = DamageBoost.new(damage_boost.source, 0.0)
	var prev_source := Global.push_damage_source(damage_source, splash_boost)
	spatter_component.spatter_all_area_zombie(enemy)
	Global.pop_damage_source(prev_source)
