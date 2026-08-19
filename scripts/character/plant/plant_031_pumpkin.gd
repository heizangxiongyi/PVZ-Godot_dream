extends Plant000Base
class_name Plant031Pumpkin

@onready var hp_stage_change_component: HpStageChangeComponent = $HpStageChangeComponent
@onready var pumpkin_back: Sprite2D = $Body/BodyCorrect/Pumpkin_back
@onready var pumpkin_front: Sprite2D = $Body/BodyCorrect/Pumpkin_front

func ready_norm():
	super()
	pumpkin_back.z_index -= 1
	## 全局南瓜前脸z_index统一为2（与玉米炮上的南瓜一致，保证相邻南瓜同层）
	pumpkin_front.z_index = 2

	## 检测是否在玉米加农炮的前轮格子上，如果是则调整图层顺序
	if row_col.y > 0:
		var left_cell = Global.main_game.plant_cell_manager.all_plant_cells[row_col.x][row_col.y - 1]
		if is_instance_valid(left_cell.plant_in_cell[Global.PlacePlantInCell.Norm]):
			var norm_plant = left_cell.plant_in_cell[Global.PlacePlantInCell.Norm]
			if norm_plant.plant_type == Global.PlantType.P048CobCannon \
			and is_instance_valid(norm_plant.plant_cell_next) \
			and norm_plant.plant_cell_next == Global.main_game.plant_cell_manager.all_plant_cells[row_col.x][row_col.y]:
				pumpkin_back.z_index = -3
				pumpkin_front.z_index = 2


func ready_norm_signal_connect():
	super()
	## 血量状态变化组件
	hp_component.signal_hp_loss.connect(hp_stage_change_component.judge_body_change)
