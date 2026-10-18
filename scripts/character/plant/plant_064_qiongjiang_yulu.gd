extends Plant000Base
class_name Plant064QiongJiangYuLu
## 琼浆玉露：水系一次性植物，种下后停留一小会儿再爆炸
## 伤害 / 化灰 / 爆炸特效暂时全部沿用樱桃炸弹

@onready var bomb_component: BombComponentBase = %BombComponent

## 种下后多久爆炸（秒）
@export var bomb_delay: float = 1.0

## 普通出战：状态机默认会直接跳 explode（转移条件是 not is_show），
## 这里把 is_show / is_idle 拉回 true，让它走 idle 播逐帧动画
func ready_norm():
	super()
	is_show = true
	is_idle = true
	## 存在期间无敌，不被僵尸啃掉（否则会提前引爆）
	is_ultimate_invincible = true
	## 手动计时，暂停时不计入（照三叶草 plant_028_blover 的写法）
	var elapsed := 0.0
	while elapsed < bomb_delay:
		if is_death or not is_inside_tree():
			return
		if not get_tree().paused:
			elapsed += get_process_delta_time()
		await get_tree().process_frame
	is_ultimate_invincible = false
	## 自杀 → 触发 character_death → 亡语 → 爆炸
	hp_component.Hp_loss_death()

## 被压扁时不显示压扁贴图，直接死亡爆炸
func be_flattened():
	if is_ultimate_invincible:
		return
	character_death_disappear()

func be_flattened_from_enemy(_character: Character000Base):
	if is_ultimate_invincible:
		return
	character_death_disappear()

## 亡语：爆炸
func death_language():
	bomb_component.judge_death_bomb()
