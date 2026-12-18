extends Bullet000ParabolaBase
class_name Bullet017FireMelon

@onready var spatter_component: SpatterComponentFireMelon = $SpatterComponent

## 灼烧持续时间
@export var burn_time: float = 3.0

func _ready() -> void:
	super()
	damage_element = Global.E_DamageElement.Fire
	spatter_component.damage_element = damage_element

## 攻击一次
func attack_once(enemy:Character000Base):
	super(enemy)
	## 溅射在 super() 之后才结算，那时基类 push/pop 已退出，不自己标来源会记成「其他」
	var prev_source := Global.push_damage_source(damage_source, damage_boost)
	spatter_component.spatter_all_area_zombie(enemy, lane, umbrella_damage_multiplier)
	Global.pop_damage_source(prev_source)
	if enemy != null:
		enemy.cancel_ice()
		enemy.be_burn(burn_time)
		enemy.cancel_wet()
