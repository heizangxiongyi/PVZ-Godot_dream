extends Node
## 管理手持角色（植物、僵尸）、道具（铲子、手套）
## 类似状态机
class_name HandManager

@onready var hm_character: HM_Character = $HM_Character
@onready var hm_item: HM_Item = $HM_Item
@onready var hm_null: HM_NUll = $HM_Null

## 手持管理器状态
enum E_HandManagerStatus{
	Null, 		## 手上什么都没拿
	Character,	## 手持角色 植物、僵尸
	Item,		## 手持道具 铲子、手套
}

## 当前手持管理器状态
var curr_hm_status := E_HandManagerStatus.Null:
	set(value):
		hm_status_change(curr_hm_status, value)
		curr_hm_status = value
## 当前植物格子
var curr_plant_cell:PlantCell = null

func _ready() -> void:
	EventBus.subscribe("main_game_click_card", _click_card)
	EventBus.subscribe("main_game_click_shovel", _click_shovel)
	EventBus.subscribe("main_game_click_glove", _click_glove)
	EventBus.subscribe("main_game_click_watering_can", _click_watering_can)
	EventBus.subscribe("main_game_click_fertilizer", _click_fertilizer)
	EventBus.subscribe("main_game_click_bug_spray", _click_bug_spray)
	EventBus.subscribe("main_game_click_chlorophyll", _click_chlorophyll)

func _process(_delta: float) -> void:
	match curr_hm_status:
		E_HandManagerStatus.Null:
			hm_null.null_process()
		E_HandManagerStatus.Character:
			hm_character.character_process()
		E_HandManagerStatus.Item:
			hm_item.item_process()

## 手持管理器状态改变
func hm_status_change(ori_status:E_HandManagerStatus, _new_status:E_HandManagerStatus):
	match ori_status:
		E_HandManagerStatus.Null:
			hm_null.exit_status()
		E_HandManagerStatus.Character:
			hm_character.exit_status()
		E_HandManagerStatus.Item:
			hm_item.exit_status()

## 初始化参数
func init_hand_manager(game_para:ResourceLevelData):
	hm_character.init_hm_character(game_para)

## 点击卡片
func _click_card(card:Card) -> void:
	## 当前手持的卡片再次点击时，放回卡槽
	if curr_hm_status == E_HandManagerStatus.Character and hm_character.curr_card == card:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("seedlift")
	curr_hm_status = E_HandManagerStatus.Character
	hm_character.click_card(card)
	## 如果当前在植物格子中
	if curr_plant_cell:
		_on_cell_mouse_enter(curr_plant_cell)

## 点击ui铲子
func _click_shovel() -> void:
	## 铲子已在手上时，再点击原卡槽位置放回铲子
	if curr_hm_status == E_HandManagerStatus.Item and hm_item.curr_hm_item_status == HM_Item.E_HmItemStatus.Shovel:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("shovel")
	curr_hm_status = E_HandManagerStatus.Item
	hm_item.click_shovel()
	# 暂停时格子可能收不到鼠标移出事件，不能重放上一次的悬停。
	if is_instance_valid(curr_plant_cell) and get_viewport().gui_get_hovered_control() == curr_plant_cell.button:
		_on_cell_mouse_enter(curr_plant_cell)
	else:
		curr_plant_cell = null

## 点击ui手套
func _click_glove() -> void:
	## 手套已在手上时，再点击原卡槽位置放回手套
	if curr_hm_status == E_HandManagerStatus.Item and hm_item.curr_hm_item_status == HM_Item.E_HmItemStatus.Glove:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("tap2")
	curr_hm_status = E_HandManagerStatus.Item
	hm_item.click_glove()
	## 如果当前在植物格子中
	if curr_plant_cell:
		_on_cell_mouse_enter(curr_plant_cell)
func _click_watering_can() -> void:
	if curr_hm_status == E_HandManagerStatus.Item and hm_item.curr_hm_item_status == HM_Item.E_HmItemStatus.WateringCan:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("tap2")
	curr_hm_status = E_HandManagerStatus.Item
	hm_item.click_watering_can()
	if curr_plant_cell:
		_on_cell_mouse_enter(curr_plant_cell)

func _click_fertilizer() -> void:
	if curr_hm_status == E_HandManagerStatus.Item and hm_item.curr_hm_item_status == HM_Item.E_HmItemStatus.Fertilizer:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("tap2")
	curr_hm_status = E_HandManagerStatus.Item
	hm_item.click_fertilizer()
	if curr_plant_cell:
		_on_cell_mouse_enter(curr_plant_cell)

func _click_bug_spray() -> void:
	if curr_hm_status == E_HandManagerStatus.Item and hm_item.curr_hm_item_status == HM_Item.E_HmItemStatus.BugSpray:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("tap2")
	curr_hm_status = E_HandManagerStatus.Item
	hm_item.click_bug_spray()
	if curr_plant_cell:
		_on_cell_mouse_enter(curr_plant_cell)

func _click_chlorophyll() -> void:
	if curr_hm_status == E_HandManagerStatus.Item and hm_item.curr_hm_item_status == HM_Item.E_HmItemStatus.Chlorophyll:
		SoundManager.play_other_SFX("tap2")
		curr_hm_status = E_HandManagerStatus.Null
		return
	SoundManager.play_other_SFX("tap2")
	curr_hm_status = E_HandManagerStatus.Item
	hm_item.click_chlorophyll()
	if curr_plant_cell:
		_on_cell_mouse_enter(curr_plant_cell)

## 鼠标点击cell
func _on_click_cell(plant_cell:PlantCell):
	match curr_hm_status:
		E_HandManagerStatus.Null:
			hm_null.click_cell(plant_cell)
		E_HandManagerStatus.Character:
			hm_character.click_cell(plant_cell)
			curr_hm_status = E_HandManagerStatus.Null
		E_HandManagerStatus.Item:
			if hm_item.click_cell(plant_cell):
				curr_hm_status = E_HandManagerStatus.Null

## 鼠标进入cell
func _on_cell_mouse_enter(plant_cell:PlantCell):
	curr_plant_cell = plant_cell
	match curr_hm_status:
		E_HandManagerStatus.Null:
			hm_null.mouse_enter(plant_cell)
		E_HandManagerStatus.Character:
			hm_character.mouse_enter(plant_cell)
		E_HandManagerStatus.Item:
			hm_item.mouse_enter(plant_cell)

## 鼠标移出cell
func _on_cell_mouse_exit(plant_cell:PlantCell):
	curr_plant_cell = null
	match curr_hm_status:
		E_HandManagerStatus.Null:
			hm_null.mouse_exit(plant_cell)
		E_HandManagerStatus.Character:
			hm_character.mouse_exit(plant_cell)
		E_HandManagerStatus.Item:
			hm_item.mouse_exit(plant_cell)

## 取消角色和道具
func _input(event):
	## 当前手持状态不为空且鼠标点击事件
	if curr_hm_status != E_HandManagerStatus.Null and event is InputEventMouseButton:
		## 鼠标在卡槽UI上时，左键点击不取消手持状态（由卡槽按钮负责放回）
		if Global.is_mouse_on_card_slot and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			return
		## 左键点击空白但鼠标在格子外接矩形（橙色区域）内时，不收回手持植物（避免点缝隙误取消）
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not curr_plant_cell:
			var bounds: Rect2 = Global.main_game.plant_cell_manager.get_all_cells_global_bounds()
			if bounds.has_point(Global.main_game.get_global_mouse_position()):
				return
		## 右键点击 或左鍵点击空白
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed or\
		event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not curr_plant_cell:
			## 装饰道具点击空白时，若有高亮植物则执行动作并收回，而非取消
			if curr_hm_status == E_HandManagerStatus.Item and event.button_index == MOUSE_BUTTON_LEFT:
				if hm_item.try_click_empty():
					curr_hm_status = E_HandManagerStatus.Null
					return
			SoundManager.play_other_SFX("tap2")
			curr_hm_status = E_HandManagerStatus.Null
