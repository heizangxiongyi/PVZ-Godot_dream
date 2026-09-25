extends Plant000DownBase
class_name Plant063WaterBasin

func init_plant(plant_init_para:Dictionary) -> void:
	super(plant_init_para)
	if plant_init_para[E_PInitAttr.CharacterInitType] != E_CharacterInitType.IsNorm:
		return
	plant_cell.curr_condition = 9

func character_death():
	super()
	plant_cell.curr_condition = plant_cell.ori_condition
