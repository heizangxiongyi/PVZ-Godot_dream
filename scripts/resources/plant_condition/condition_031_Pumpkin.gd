extends ResourcePlantCondition
class_name ResourcePlantConditionPumpkin

## 南瓜头（壳类植物）种植条件
## 猫尾草会取代莲叶成为水中的立足点，因此南瓜头可以直接种在猫尾草上

## 判断是否为猫尾草（考虑模仿者）
func _is_cattail_plant(plant:Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if plant.plant_type == Global.PlantType.P044Cattail:
		return true
	if plant is Plant999Imitater:
		var imitater := plant as Plant999Imitater
		return imitater.imitater_plant_type == Global.PlantType.P044Cattail
	return false

## 南瓜头种植判定
## 地形符合（草地/花盆/睡莲）时正常种植；
## 特判：Norm 位置有猫尾草时，猫尾草充当水中立足点，即使没有莲叶也能种植
func judge_special_plants_condition(plant_cell:PlantCell) -> bool:
	## Shell 位置已有植物不能种
	if is_instance_valid(plant_cell.plant_in_cell[place_plant_in_cell]):
		return false
	## 普通地形判定
	if plant_cell.can_common_plant and plant_condition & plant_cell.curr_condition:
		return true
	## 特判：Norm 位置有猫尾草，视为有水中立足点
	var norm_plant:Plant000Base = plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]
	return plant_cell.can_common_plant and _is_cattail_plant(norm_plant)