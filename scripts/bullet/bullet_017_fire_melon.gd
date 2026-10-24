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
	spatter_component.spatter_all_area_zombie(enemy, lane)
	if enemy != null:
		enemy.cancel_ice()
		enemy.be_burn(burn_time)
		enemy.cancel_wet()
