extends Node
## 手持管理器，铲子、手套
class_name HM_Item

@onready var ui_shovel: UIShovel = %UIShovel
@onready var real_shovel: RealShovel = %RealShovel
@onready var ui_glove: UIGlove = %UIGlove
@onready var real_glove: RealGlove = %RealGlove
@onready var temporary_character: Node2D = %TemporaryCharacter

## 手持道具状态
enum E_HmItemStatus{
	Null,
	Shovel,
	Glove
}
var curr_hm_item_status := E_HmItemStatus.Null

## 当前鼠标所在格子
var curr_plant_cell :PlantCell

## 当前铲子选择植物
var plant_be_shovel_look:Plant000Base
## 当前铲子所在格子植物数量
var curr_shovel_look_plant_num:int = 0

## 当前手套悬停预览的植物
var glove_look_plant:Plant000Base
## 当前手套拿起的植物
var glove_plant:Plant000Base
## 手套拿起植物所在格子
var glove_plant_cell:PlantCell
## 手套拿起植物时的存档数据
var glove_save_data:Dictionary = {}
## 跟随手套显示的植物预览
var glove_carried_visual:Node2D
## 目标格子上的半透明虚影
var glove_cell_shadow:Node2D


func click_shovel():
	curr_hm_item_status = E_HmItemStatus.Shovel
	real_shovel.change_is_using(true)

func click_glove():
	curr_hm_item_status = E_HmItemStatus.Glove
	real_glove.change_is_using(true)

func item_process() -> void:
	## 手套拿起植物后由 real_glove 跟随鼠标显示
	if curr_hm_item_status == E_HmItemStatus.Glove:
		return
	## 如果有预铲植物并且当前格子有多个植物时
	if plant_be_shovel_look and curr_shovel_look_plant_num >= 2:
		var new_plant_be_shovel_look = curr_plant_cell.return_plant_be_shovel_look()
		if new_plant_be_shovel_look == plant_be_shovel_look:
			pass
		else:
			plant_be_shovel_look.be_shovel_look_end()
			plant_be_shovel_look = new_plant_be_shovel_look
			plant_be_shovel_look.be_shovel_look()

## 鼠标进入cell
func mouse_enter(plant_cell:PlantCell):
	curr_plant_cell = plant_cell
	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 获取当前格子植物数量
			curr_shovel_look_plant_num = plant_cell.get_curr_plant_num()
			if curr_shovel_look_plant_num >= 1:
				plant_be_shovel_look = plant_cell.return_plant_be_shovel_look()
				plant_be_shovel_look.be_shovel_look()
		E_HmItemStatus.Glove:
			## 还没拿起植物时，悬停预览可以搬的植物
			if glove_plant == null:
				var curr_plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
				if is_instance_valid(curr_plant):
					glove_look_plant = curr_plant
					glove_look_plant.be_shovel_look()
			else:
				_glove_update_cell_shadow(plant_cell)

## 鼠标移出cell
@warning_ignore("unused_parameter")
func mouse_exit(plant_cell:PlantCell):
	curr_plant_cell = null

	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 如果有被铲子关注的植物
			if plant_be_shovel_look:
				plant_be_shovel_look.be_shovel_look_end()
				plant_be_shovel_look = null
				curr_shovel_look_plant_num = 0
		E_HmItemStatus.Glove:
			if glove_plant != null:
				_glove_clear_cell_shadow()
			if is_instance_valid(glove_look_plant):
				glove_look_plant.be_shovel_look_end()
				glove_look_plant = null


## 点击铲掉植物
@warning_ignore("unused_parameter")
func click_cell(plant_cell:PlantCell) -> bool:
	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 如果有被铲子关注的植物
			if plant_be_shovel_look:
				SoundManager.play_other_SFX("plant2")
				plant_be_shovel_look.be_shovel_kill()
				return true
			return true
		E_HmItemStatus.Glove:
			## 第一次点击拿起植物，第二次点击放下植物
			if glove_plant == null:
				_glove_pick_up(plant_cell)
				return false
			else:
				return _glove_click_target_cell(plant_cell)
	return false


## 退出当前状态
func exit_status():
	curr_hm_item_status = E_HmItemStatus.Null
	if plant_be_shovel_look:
		plant_be_shovel_look.be_shovel_look_end()
	plant_be_shovel_look = null
	curr_shovel_look_plant_num = 0
	real_shovel.change_is_using(false)
	ui_shovel.ui_shovel_appear()

	if is_instance_valid(glove_look_plant):
		glove_look_plant.be_shovel_look_end()
	glove_look_plant = null
	_glove_cancel()
	real_glove.change_is_using(false)
	ui_glove.ui_glove_appear()

#region 手套搬移植物

## 拿起植物
func _glove_pick_up(plant_cell:PlantCell):
	var plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
	if plant == null or not is_instance_valid(plant):
		return
	glove_plant = plant
	glove_plant_cell = plant_cell
	glove_save_data = plant.gat_save_game_data_plant()
	if plant is Plant999Imitater:
		glove_save_data["imitater_plant_type"] = (plant as Plant999Imitater).imitater_plant_type

	if is_instance_valid(glove_look_plant):
		glove_look_plant.be_shovel_look_end()
		glove_look_plant = null

	glove_plant.visible = false
	glove_carried_visual = glove_plant.body.duplicate() as Node2D
	real_glove.add_child(glove_carried_visual)
	glove_carried_visual.z_index = -1

## 点击目标格子
func _glove_click_target_cell(target_cell:PlantCell) -> bool:
	if target_cell == glove_plant_cell:
		_glove_cancel()
		return true
	if _glove_can_place(target_cell):
		_glove_place(target_cell)
		return true
	return false

## 目标格子是否可以放置
func _glove_can_place(target_cell:PlantCell) -> bool:
	if glove_save_data.is_empty() or target_cell == null:
		return false
	var plant_type:Global.PlantType = int(glove_save_data["plant_type"])
	if glove_save_data.has("imitater_plant_type"):
		plant_type = int(glove_save_data["imitater_plant_type"])
	var plant_condition:ResourcePlantCondition = Global.get_plant_info(plant_type, Global.PlantInfoAttribute.PlantConditionResource)
	return plant_condition.judge_is_can_plant(target_cell, plant_type)

## 更新目标格子上的半透明植物虚影
func _glove_update_cell_shadow(target_cell:PlantCell):
	## 原格子始终显示虚影，其他格子按能否种植判断
	if target_cell != glove_plant_cell and not _glove_can_place(target_cell):
		_glove_clear_cell_shadow()
		return
	if not _glove_create_cell_shadow():
		return
	var plant_type:Global.PlantType = int(glove_save_data["plant_type"])
	if glove_save_data.has("imitater_plant_type"):
		plant_type = int(glove_save_data["imitater_plant_type"])
	var plant_condition:ResourcePlantCondition = Global.get_plant_info(plant_type, Global.PlantInfoAttribute.PlantConditionResource)
	glove_cell_shadow.global_position = target_cell.get_new_plant_static_shadow_global_position(plant_condition.place_plant_in_cell)

## 创建目标格子虚影，返回是否创建成功
func _glove_create_cell_shadow() -> bool:
	if is_instance_valid(glove_cell_shadow):
		return true
	if not is_instance_valid(glove_carried_visual):
		return false
	glove_cell_shadow = glove_carried_visual.duplicate() as Node2D
	temporary_character.add_child(glove_cell_shadow)
	glove_cell_shadow.position = Vector2.ZERO
	glove_cell_shadow.modulate = Color(1, 1, 1, 0.5)
	return true

## 清除目标格子虚影
func _glove_clear_cell_shadow():
	if is_instance_valid(glove_cell_shadow):
		glove_cell_shadow.queue_free()
	glove_cell_shadow = null

## 放下植物
func _glove_place(target_cell:PlantCell):
	var plant_type:Global.PlantType = int(glove_save_data["plant_type"])
	var is_imitater:bool = bool(glove_save_data.get("is_imitater_material", false))
	if glove_save_data.has("imitater_plant_type"):
		plant_type = int(glove_save_data["imitater_plant_type"])
		is_imitater = true
	var new_plant:Plant000Base = target_cell.create_plant(plant_type, is_imitater)
	if new_plant == null:
		return
	new_plant.load_game_data_plant(glove_save_data)
	if is_instance_valid(glove_plant):
		glove_plant.be_shovel_kill()
	_glove_clear_carried()

## 取消拿起，恢复植物显示
func _glove_cancel():
	if is_instance_valid(glove_plant):
		glove_plant.visible = true
	_glove_clear_carried()

## 清空手套搬运数据
func _glove_clear_carried():
	_glove_clear_cell_shadow()
	if is_instance_valid(glove_carried_visual):
		glove_carried_visual.queue_free()
	glove_carried_visual = null
	glove_plant = null
	glove_plant_cell = null
	glove_save_data.clear()

#endregion
