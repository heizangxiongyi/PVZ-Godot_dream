extends TextureRect
class_name AlmanacPlantPage

## 卡片父节点
@onready var card_grid_container: GridContainer = $CardGridContainer
@onready var almanac_character_show_panel: AlmanacCharacterShowPanel = $AlmanacCharacterShowPanel
## 分页按钮
@onready var prev_page_button: TextureButton = $PrevPageButton
@onready var next_page_button: TextureButton = $NextPageButton
@onready var page_label: Label = $PageLabel

## 每页卡片数量（6 行 × 8 列）
const PAGE_SIZE := 48

## 翻页按钮「点一下变暗」的反馈：压下去快、在暗处停一下、再慢慢回弹
## ⚠️ 不再按「能不能翻」把按钮长期压暗（disable 那种灰），按钮始终是原色，
##    只有真正点下去的那一下才暗一瞬 —— 到底了也一样闪，只是不翻页。
const PRESS_FLASH_COLOR := Color(0.6, 0.6, 0.6)
const PRESS_FLASH_DOWN := 0.07
## 停在最暗处的时长，想让"暗一下"更长就调这个
const PRESS_FLASH_HOLD := 0.12
const PRESS_FLASH_UP := 0.18

## 每个按钮正在跑的反馈 tween：连点要先掐掉上一条，否则两次 modulate 会打架
var _press_flash_tweens: Dictionary = {}

## 当前页（从 1 开始）
var curr_page := 1
## 总页数
var total_page_count := 1
## 所有有图鉴数据的植物类型
var all_plant_types: Array = []


func init_almanac_page() -> void:
	## 收集有图鉴数据的植物类型
	all_plant_types.clear()
	for plant_type in Global.curr_plant:
		var curr_plant_name = Global.get_plant_info(plant_type, Global.PlantInfoAttribute.PlantName)
		## 如果有图鉴数据
		if Global.data_almanac["Plant"].has(curr_plant_name):
			all_plant_types.append(plant_type)

	## 连接分页按钮信号
	prev_page_button.pressed.connect(_on_prev_page_pressed)
	next_page_button.pressed.connect(_on_next_page_pressed)

	## 计算总页数并显示第一页
	total_page_count = maxi(1, ceili(all_plant_types.size() / float(PAGE_SIZE)))
	update_page()

	## 默认展示第一个植物
	if not all_plant_types.is_empty():
		almanac_character_show_panel.almanac_update_plant_panel(all_plant_types[0])


## 刷新当前页的卡片
func update_page() -> void:
	## 清空旧卡片
	for old_card in card_grid_container.get_children():
		old_card.free()

	## 填充当前页
	var start_index := (curr_page - 1) * PAGE_SIZE
	var end_index := mini(all_plant_types.size(), start_index + PAGE_SIZE)
	for i in range(start_index, end_index):
		var curr_plant_type = all_plant_types[i]
		var curr_plant_card: Card = AllCards.all_plant_card_prefabs[curr_plant_type].duplicate()
		card_grid_container.add_child(curr_plant_card)
		curr_plant_card.signal_card_click.connect(almanac_character_show_panel.almanac_update_plant_panel.bind(curr_plant_card.card_plant_type))

	## 更新页码（按钮不再有常驻的"禁用变暗"状态）
	page_label.text = "%d/%d" % [curr_page, total_page_count]


## 点下去的那一下暗一下，然后弹回原色
func _flash_press(button: TextureButton) -> void:
	var old: Tween = _press_flash_tweens.get(button)
	if old != null and old.is_valid():
		old.kill()
	var tween := create_tween()
	_press_flash_tweens[button] = tween
	tween.tween_property(button, "modulate", PRESS_FLASH_COLOR, PRESS_FLASH_DOWN)
	tween.tween_interval(PRESS_FLASH_HOLD)
	tween.tween_property(button, "modulate", Color.WHITE, PRESS_FLASH_UP)


## 上一页
func _on_prev_page_pressed() -> void:
	_flash_press(prev_page_button)
	## 已经在第一页：只给点击反馈，不重画卡片
	if curr_page <= 1:
		return
	curr_page -= 1
	update_page()


## 下一页
func _on_next_page_pressed() -> void:
	_flash_press(next_page_button)
	## 已经在最后一页：只给点击反馈，不重画卡片
	if curr_page >= total_page_count:
		return
	curr_page += 1
	update_page()
