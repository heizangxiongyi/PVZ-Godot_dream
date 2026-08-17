extends ResourcePlantCondition
class_name ResourcePlantConditionCobCannon

## 玉米加农炮判定是否可以种植

## 手套搬移专用判定：玉米加农炮需要两格空间，且不能放在最后一列
func judge_is_can_plant_move(plant_cell: PlantCell, curr_plant_type: Global.PlantType) -> bool:
	# 不能放在最后一列或倒数第二列（前轮需要一格）
	var max_col = Global.main_game.plant_cell_manager.row_col.y
	if plant_cell.row_col.y >= max_col - 1:
		return false
	if not plant_cell.can_common_plant:
		return false
	# 当前格子和前轮格子的地形必须符合玉米炮的种植条件
	if (plant_condition & plant_cell.curr_condition) == 0:
		return false
	var next_plant_cell = Global.main_game.plant_cell_manager.all_plant_cells[plant_cell.row_col.x][plant_cell.row_col.y + 1]
	if (plant_condition & next_plant_cell.curr_condition) == 0:
		return false
	# 两个格子的norm位置必须为空
	if is_instance_valid(plant_cell.plant_in_cell[place_plant_in_cell]):
		return false
	if is_instance_valid(next_plant_cell.plant_in_cell[place_plant_in_cell]):
		return false
	return true
func judge_special_plants_condition(plant_cell:PlantCell) -> bool:
	if get_preplant_purple(plant_cell, Global.PlantType.P048CobCannon) != null:
		return true
	return false

## 判段是否存在紫卡预种植植物,并且不存在南瓜壳
func _judge_pre_plant(plant_cell:PlantCell) -> bool:
	return is_instance_valid(plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]) \
	and plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm].plant_type == Global.PlantType.P035CornPult \
	and not is_instance_valid(plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell])

## 获取当前格子紫卡预种植植物
## 返回预种植植物,若当前植物格子可以种植紫卡,返回预种植紫卡,
func get_preplant_purple(plant_cell:PlantCell, _curr_plant_type:Global.PlantType) ->Plant000Base:
	## 非最后一列,前轮有植物,且没有南瓜
	if plant_cell.row_col.y < Global.main_game.plant_cell_manager.row_col.y-1 and\
	_judge_pre_plant(plant_cell) and _judge_pre_plant(Global.main_game.plant_cell_manager.all_plant_cells[plant_cell.row_col.x][plant_cell.row_col.y+1]):
		return plant_cell.plant_in_cell[Global.PlacePlantInCell.Norm]
	else:
		return null

