extends Plant000Base
class_name Plant016DoomShroom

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

func ready_norm_signal_connect():
	super()
	bomb_component.signal_bomb_once.connect(plant_cell.create_crater)

## 手套搬移后把弹坑信号重绑到新格子
func on_move_to_new_plant_cell(old_plant_cell: PlantCell, new_plant_cell: PlantCell):
	if is_instance_valid(old_plant_cell) and bomb_component.signal_bomb_once.is_connected(old_plant_cell.create_crater):
		bomb_component.signal_bomb_once.disconnect(old_plant_cell.create_crater)
	if not bomb_component.signal_bomb_once.is_connected(new_plant_cell.create_crater):
		bomb_component.signal_bomb_once.connect(new_plant_cell.create_crater)

## 亡语
func death_language():
	bomb_component.judge_death_bomb()
