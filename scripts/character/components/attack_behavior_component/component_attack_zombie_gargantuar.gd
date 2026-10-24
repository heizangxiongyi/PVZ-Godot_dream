extends AttackComponentBase
class_name AttackComponentZombieGargantuar
"""
攻击动画开始时,获取攻击对象
攻击造成伤害时,判断攻击对象是否死亡,若死亡,则攻击空气
若没死亡:
	攻击植物时,该植物格子所有植物被压扁
	攻击僵尸时,该僵尸受穿透伤害1800
"""
## 攻击动画开始时检测敌人
var enemy:Character000Base
## 攻击罐子
var pot:ScaryPot
## 攻击脑子
var brain:BrainOnZombieMode
## 攻击动画开始时锁定的植物格子。
## 抬锤到落锤之间隔着十几帧，这段时间里植物可能被手套搬走、被铲掉、被别的伤害打死。
## 落锤时必须以「当时锁定要砸的那一格」为准，不能读 enemy.plant_cell
## （手套搬移会把 plant_cell 改成新格子，砸下去就会砸到搬过去的位置）。
var target_cell:PlantCell

## 动画开始时,获取攻击对象
func anim_start():
	target_cell = null
	if is_instance_valid(detect_component.enemy_can_be_attacked):
		enemy = detect_component.enemy_can_be_attacked
		if enemy is Plant000Base:
			target_cell = (enemy as Plant000Base).plant_cell
	if is_instance_valid(detect_component.pot):
		pot = detect_component.pot
	elif is_instance_valid(detect_component.brain):
		brain = detect_component.brain

## 攻击一次，动画调用
func attack_once():
	if is_instance_valid(pot):
		pot.open_pot_be_gargantuar()
		SoundManager.play_character_SFX("gargantuar_thump")
		return
	elif is_instance_valid(brain):
		brain.be_flattened()
		SoundManager.play_character_SFX("gargantuar_thump")
		return
	if is_instance_valid(enemy) and not owner.is_death:
		if enemy is Plant000Base:
			## 只有植物还站在抬锤时锁定的那一格才砸得到；
			## 被手套搬到别处 → 原格子已经是空的，落锤砸空，搬走的植物不受伤
			if is_instance_valid(target_cell) and (enemy as Plant000Base).plant_cell == target_cell:
				target_cell.be_gargantuar_attack(owner)
		elif enemy is Zombie000Base:
			enemy.be_attacked_bullet(1800, Global.AttackMode.Penetration, true, true)
		## 砸空也要有落锤声（动画本身就是一锤砸到地上）
		SoundManager.play_character_SFX("gargantuar_thump")


## 修改速度
func owner_update_speed(_speed_product:float):
	pass
