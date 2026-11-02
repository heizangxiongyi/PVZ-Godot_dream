extends ResourcePlantCondition
class_name ResourcePlantConditionCattail

const PRE_PLANT_TYPES: Array[Global.PlantType] = [
	Global.PlantType.P017LilyPad,
	Global.PlantType.P063WaterBasin,
]

func get_preplant_purple(plant_cell: PlantCell, curr_plant_type: Global.PlantType) -> Plant000Base:
	var down_plant: Plant000Base = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	if is_instance_valid(down_plant) and down_plant.plant_type in PRE_PLANT_TYPES:
		if not is_instance_valid(plant_cell.plant_in_cell[place_plant_in_cell]):
			return down_plant
	return null

func judge_purple_card_can_plant(all_plant_cells, curr_plant_type: Global.PlantType) -> bool:
	for plant_cells_row in all_plant_cells:
		for plant_cell in plant_cells_row:
			if get_preplant_purple(plant_cell, curr_plant_type) != null:
				return true
	return false

## 猫尾草种在水盆上时保留水盆；种莲叶上时取代莲叶（原版行为）
func should_replace_pre_plant(pre_plant: Plant000Base) -> bool:
	if pre_plant != null and is_instance_valid(pre_plant) and pre_plant.plant_type == Global.PlantType.P063WaterBasin:
		return false
	return true

func get_all_preplant_purple(all_plant_cells, curr_plant_type: Global.PlantType):
	var all_preplant_purple: Array[Plant000Base]
	for plant_cells_row in all_plant_cells:
		for plant_cell in plant_cells_row:
			var preplant_purple: Plant000Base = get_preplant_purple(plant_cell, curr_plant_type)
			if preplant_purple != null:
				all_preplant_purple.append(preplant_purple)
	return all_preplant_purple

func judge_is_can_plant_move(plant_cell: PlantCell, curr_plant_type: Global.PlantType) -> bool:
	if not plant_cell.can_common_plant:
		return false
	## 主体位置必须空着
	if is_instance_valid(plant_cell.plant_in_cell[place_plant_in_cell]):
		return false
	## 目标格已经有莲叶/水盆 → 照常能放
	var down_plant: Plant000Base = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	if is_instance_valid(down_plant) and down_plant.plant_type in PRE_PLANT_TYPES:
		return true
	## 手套搬移专用放宽（2026-11-02）：猫尾草种下时会把脚下的莲叶吃掉
	## （`should_replace_pre_plant` 对莲叶返回 true → 莲叶 character_death_disappear()，
	## 格子地形同步从 17「无|睡莲」退回 9「无|水」），所以它所在的格子根本没有莲叶。
	## 若这里仍然强求「Down 必须有莲叶」，它一被手套拿起就再也放不回任何水面（连原地都不能放）。
	## 按"它自己就是水中立足点"处理：只要目标格原始地形是水、主体位置空着，就允许放下。
	## 注意用 ori_condition 而不是 curr_condition —— 莲叶会把水的位翻掉（9 → 17），
	## 而放下的那一刻莲叶已经不在了，curr_condition 不足以判断"这是不是水格"。
	if plant_cell.ori_condition & 8:
		return true
	return false
