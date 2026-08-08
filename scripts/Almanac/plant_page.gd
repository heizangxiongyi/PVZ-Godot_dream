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

	## 更新按钮状态和页码
	prev_page_button.disabled = curr_page <= 1
	next_page_button.disabled = curr_page >= total_page_count
	prev_page_button.modulate = Color(0.6, 0.6, 0.6) if prev_page_button.disabled else Color.WHITE
	next_page_button.modulate = Color(0.6, 0.6, 0.6) if next_page_button.disabled else Color.WHITE
	page_label.text = "%d/%d" % [curr_page, total_page_count]


## 上一页
func _on_prev_page_pressed() -> void:
	curr_page = maxi(1, curr_page - 1)
	update_page()


## 下一页
func _on_next_page_pressed() -> void:
	curr_page = mini(total_page_count, curr_page + 1)
	update_page()
