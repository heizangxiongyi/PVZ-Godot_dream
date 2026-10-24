extends SpatterComponent
class_name SpatterComponentFireMelon

## 火溅射：范围伤害 + 烤化冰冻
## 灼烧持续时间
@export var burn_time: float = 3.0
func attack_enemy(enemy:Character000Base, damage_per_enemy:int):
	enemy.be_attacked_bullet(damage_per_enemy, Global.AttackMode.Penetration, true, false, damage_element)
	enemy.cancel_ice()
	enemy.be_burn(burn_time)
	enemy.cancel_wet()
