extends Bullet000ParabolaBase
class_name Bullet017FireMelon

@onready var spatter_component: SpatterComponentFireMelon = $SpatterComponent

## 攻击一次
func attack_once(enemy:Character000Base):
	super(enemy)
	spatter_component.spatter_all_area_zombie(enemy, lane)
	if enemy != null:
		enemy.cancel_ice()
