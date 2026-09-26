extends Plant000Base
class_name Plant044Cattail

## 种在水盆上时往上偏移3像素
const WATER_BASIN_OFFSET := Vector2(0, -3)
var _is_offset_applied: bool = false

@onready var attack_component: AttackComponentBulletTrack = $AttackComponent


func init_plant(plant_init_para: Dictionary) -> void:
	super(plant_init_para)
	if plant_init_para[E_PInitAttr.CharacterInitType] != E_CharacterInitType.IsNorm:
		return
	_apply_water_basin_offset()

## 如果种在水盆上则往上偏移，离开水盆则还原
func _apply_water_basin_offset():
	var down_plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	var should_offset: bool = down_plant != null and down_plant.plant_type == Global.PlantType.P063WaterBasin
	if should_offset and not _is_offset_applied:
		position += WATER_BASIN_OFFSET
		_is_offset_applied = true
	elif not should_offset and _is_offset_applied:
		position -= WATER_BASIN_OFFSET
		_is_offset_applied = false

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(attack_component.owner_update_speed)

func on_take_out_plant_cell(_plant_cell: PlantCell):
	attack_component.disable_component(ComponentNormBase.E_IsEnableFactor.Global)

func on_move_to_new_plant_cell(_old_plant_cell: PlantCell, _new_plant_cell: PlantCell):
	_apply_water_basin_offset()
	attack_component.enable_component(ComponentNormBase.E_IsEnableFactor.Global)
	if is_instance_valid(attack_component.detect_component_global):
		attack_component.detect_component_global.enable_component(ComponentNormBase.E_IsEnableFactor.Global)
