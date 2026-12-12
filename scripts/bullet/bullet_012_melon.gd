extends Bullet000ParabolaBase
class_name Bullet012Melon


@onready var spatter_component: SpatterComponent = $SpatterComponent

## 攻击一次
func attack_once(enemy:Character000Base):
	super(enemy)
	## 溅射在 super() 之后才结算，那时基类 push/pop 已退出，不自己标来源会记成「其他」
	var prev_source := Global.push_damage_source(damage_source)
	spatter_component.spatter_all_area_zombie(enemy, lane, umbrella_damage_multiplier)
	Global.pop_damage_source(prev_source)
