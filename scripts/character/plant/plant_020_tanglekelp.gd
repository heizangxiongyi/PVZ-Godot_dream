extends Plant000Base
class_name Plant020Tanglekelp

## 种在水盆上时的位置偏移（往上3像素）
const WATER_BASIN_OFFSET := Vector2(0, -5)

var _is_offset_applied: bool = false

@onready var grap_component: GrapComponent = $GrapComponent
@onready var detect_component: DetectComponent = $DetectComponent


func init_plant(plant_init_para: Dictionary) -> void:
	super(plant_init_para)
	if plant_init_para[E_PInitAttr.CharacterInitType] != E_CharacterInitType.IsNorm:
		return
	_apply_water_basin_offset()

func on_move_to_new_plant_cell(old_plant_cell: PlantCell, new_plant_cell: PlantCell):
	super(old_plant_cell, new_plant_cell)
	_apply_water_basin_offset()

## 如果种在水盆上则往上偏移3像素，离开水盆则还原
func _apply_water_basin_offset():
	var down_plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	var should_offset: bool = down_plant != null and down_plant.plant_type == Global.PlantType.P063WaterBasin
	if should_offset and not _is_offset_applied:
		position += WATER_BASIN_OFFSET
		_is_offset_applied = true
	elif not should_offset and _is_offset_applied:
		position -= WATER_BASIN_OFFSET
		_is_offset_applied = false

func ready_norm_signal_connect():
	super()
	detect_component.signal_can_attack.connect(start_grap_zombie)

## 开始攻击
func start_grap_zombie():
	grap_in_pool(detect_component.enemy_can_be_attacked)
	blink_component.disable_component(ComponentNormBase.E_IsEnableFactor.Attack)

## 拖入水中
func grap_in_pool(target_zombie:Zombie000Base):
	grap_component.activate_it_to_grap_zombie(target_zombie)
	await get_tree().create_timer(0.3).timeout
	# 水花
	var splash:Splash = SceneRegistry.SPLASH.instantiate()
	plant_cell.add_child(splash)
	splash.global_position = global_position + Vector2(0, 10)

	var tween:Tween = create_tween()
	tween.tween_property(self, "position", position + Vector2(0, 10), 0.5)
	await tween.finished

	character_death()
