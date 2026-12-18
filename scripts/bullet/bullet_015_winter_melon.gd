extends Bullet000ParabolaBase
class_name Bullet015WinterMelon


@export var time_be_decelerated :float = 3.0
@onready var spatter_component: SpatterComponentWinterMelon = $SpatterComponent

func _ready() -> void:
	super()
	damage_element = Global.E_DamageElement.Ice
	spatter_component.damage_element = damage_element
	spatter_component.time_be_decelerated = time_be_decelerated

## 攻击一次
func attack_once(enemy:Character000Base):
	super(enemy)
	## 溅射在 super() 之后才结算，那时基类 push/pop 已退出，不自己标来源会记成「其他」
	var prev_source := Global.push_damage_source(damage_source, damage_boost)
	spatter_component.spatter_all_area_zombie(enemy, lane, umbrella_damage_multiplier)
	Global.pop_damage_source(prev_source)
	if enemy != null:
		enemy.be_ice_decelerate(time_be_decelerated)
