extends BombComponentNorm
class_name BombComponentWater

## 琼浆玉露：不是杀伤型炸弹
## 伤害只等于两颗豌豆（40），死亡走正常流程不播灰烬
## 真正的功能是把 3x3 范围内的僵尸打成湿身状态

## 湿身持续时间
@export var wet_time: float = 6.0

## 水爆音效音量补偿（dB）：+6 dB = 振幅 ×2，与落地水声保持一致
@export var bomb_sfx_volume_db: float = 6.0


## 覆盖基类，只为了给这一个音效多加音量
func _play_bome_sfx() -> void:
	SoundManager.play_character_SFX(bomb_sfx, bomb_sfx_volume_db)


## 范围内所有僵尸：吃一颗豌豆的伤害 + 附加湿身
## 不走基类的 be_bomb()，因为那条路固定用穿透模式并且会触发灰烬动画
func _bomb_all_enemy() -> void:
	var zombies: Array[Zombie000Base] = []
	for area in area_2d_bomb.get_overlapping_areas():
		var area_owner = area.owner
		if area_owner is Zombie000Base:
			var zombie: Zombie000Base = area_owner as Zombie000Base
			if zombie.curr_be_attack_status & can_attack_zombie_status:
				if not zombies.has(zombie) and judge_lane(zombie):
					zombies.append(zombie)

	for zombie in zombies:
		## 和豌豆一样按「二类防具 → 一类防具 → 本体」的顺序结算
		zombie.be_attacked_bullet(bomb_value, Global.AttackMode.Norm, true, true, Global.E_DamageElement.Water)
		## 被这一下打死的就别再挂湿身了
		if is_instance_valid(zombie) and not zombie.is_death:
			zombie.be_wet(wet_time)
