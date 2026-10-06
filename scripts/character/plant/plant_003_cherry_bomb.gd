extends Plant000Base
class_name Plant003CherryBomb

@onready var bomb_component: BombComponentBase = %BombComponent

## 被压扁时不显示压扁贴图，直接死亡爆炸
func be_flattened():
	if is_ultimate_invincible:
		return
	character_death_disappear()

func be_flattened_from_enemy(_character: Character000Base):
	if is_ultimate_invincible:
		return
	character_death_disappear()

## 亡语
func death_language():
	bomb_component.judge_death_bomb()
