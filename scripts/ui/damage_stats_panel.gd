extends CanvasLayer
class_name DamageStatsPanel
## 伤害统计面板（结算 / 菜单通用）
## 美术：用选关/挑战界面那张「灰石标题条 + 米黄板面 + 深棕边框」贴图（Challenge_Background.jpg），
## 对齐正版伤害统计的观感 —— 灰条上写标题，米黄板面上排「卡面 + 名字 + 总伤害」，黑色粗线分隔。

## 玩家点了哪个按钮，参数是选项 key（见 Global.DAMAGE_STATS_OPTION_*）
signal chosen(option: StringName)

const PVZ_THEME_PATH := "res://data/PVZ_theme.tres"
## 面板底板：选关/挑战界面贴图（800×600，自带灰石标题条、米黄板面、深棕边框）
const PANEL_BG_PATH := "res://assets/image/ui/ui_level/Challenge_Background.jpg"
## 关闭按钮（米黄木牌，111×26，选关界面同款）
const BUTTON_TEXTURE_PATH := "res://assets/image/ui/ui_level/SeedChooser_Button2.png"

## 面板尺寸 = 贴图原尺寸，1:1 不拉伸
const PANEL_SIZE := Vector2(800.0, 600.0)
## 标题贴在贴图自带的灰石条上
const TITLE_TOP := 24.0
const TITLE_HEIGHT := 38.0
## 列表区（米黄板面）
const LIST_TOP := 96.0
const LIST_BOTTOM := 544.0
const MARGIN_X := 44.0
## 行高：卡面 70 + 上下各 2px（卡面到上下两条横线的距离）
const ROW_HEIGHT := 74.0
## 行间隔：0。线画在行底，行与行之间不再另留空，
## 卡面到上下两条线的距离就只由行内的居中边距（2px）决定，上下一致
const ROW_GAP := 0.0
## 行内容左内缩（卡面不贴左边缘）
const ROW_CONTENT_INSET_X := 20.0
## 黑色分割线：厚度 / 左右内缩
const ROW_LINE_HEIGHT := 3.0
const ROW_LINE_INSET_X := 12.0
## 卡面原始尺寸 50×70
const CARD_BASE_SIZE := Vector2(50.0, 70.0)
const CARD_SCALE := 1.0

## 配色（对齐正版伤害统计：浅底深字，黑线分隔）
const COLOR_TITLE := Color(1.0, 1.0, 1.0)
const COLOR_TEXT := Color(0.42, 0.24, 0.07)
const COLOR_TEXT_DIM := Color(0.45, 0.30, 0.15)
const COLOR_AMOUNT := Color(0.50, 0.20, 0.06)
const COLOR_LINE := Color(0.10, 0.08, 0.05)

## 底部按钮
const BUTTON_MIN_WIDTH := 180.0
const BUTTON_HEIGHT := 30.0
const BUTTON_GAP := 24.0

var _theme: Theme
var _panel: Control
var _rows: VBoxContainer
var _buttons: Array[Button] = []
## 要显示哪些按钮，由调用方在 add_child 之前通过 setup_options() 决定
var _options: Array = [Global.DAMAGE_STATS_OPTION_CLOSE]
## 兼容旧调用（结算/菜单会传 WOOD/STONE），新美术统一不再区分
var _panel_style: Global.E_DamagePanelStyle = Global.E_DamagePanelStyle.STONE


## 设置底部按钮（必须在 add_child 之前调用，_ready() 里就要按它建按钮）
func setup_options(options: Array) -> void:
	if options.is_empty():
		_options = [Global.DAMAGE_STATS_OPTION_CLOSE]
		return
	_options = options.duplicate()


## 设置美术风格（保留兼容旧调用；新美术统一不再区分风格）
func setup_style(style: Global.E_DamagePanelStyle) -> void:
	_panel_style = style


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_theme = load(PVZ_THEME_PATH) as Theme
	## 自己负责暂停：面板关掉再解开（调用方不用管暂停状态）
	Global.start_tree_pause(Global.E_PauseFactor.DamageStats)
	_build_ui()
	_fill_rows()
	_play_appear_anim()
	SoundManager.setup_ui_main_game_sound(self)


#region 构建界面
func _build_ui() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = _theme
	add_child(root)

	## 半透明遮罩：挡住下面的草坪，同时不让点击穿透到战场
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	_panel = Panel.new()
	_panel.name = "Panel"
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.size = PANEL_SIZE
	_panel.position = -PANEL_SIZE * 0.5
	_panel.add_theme_stylebox_override(&"panel", _make_panel_stylebox())
	root.add_child(_panel)

	## 标题：贴在自带的灰石条上，白字黑描边
	var title := Label.new()
	title.name = "Title"
	title.text = "伤害统计"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 30)
	title.add_theme_color_override(&"font_color", COLOR_TITLE)
	title.add_theme_color_override(&"font_outline_color", Color(0.10, 0.09, 0.08))
	title.add_theme_constant_override(&"outline_size", 5)
	title.position = Vector2(0.0, TITLE_TOP)
	title.size = Vector2(PANEL_SIZE.x, TITLE_HEIGHT)
	_panel.add_child(title)

	## 列表
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.position = Vector2(MARGIN_X, LIST_TOP)
	scroll.size = Vector2(PANEL_SIZE.x - MARGIN_X * 2.0, LIST_BOTTOM - LIST_TOP)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_panel.add_child(scroll)
	## 滚动条：深棕细条
	var vbar := scroll.get_v_scroll_bar()
	vbar.custom_minimum_size = Vector2(10.0, 0.0)
	vbar.add_theme_stylebox_override(&"scroll", StyleBoxEmpty.new())
	vbar.add_theme_stylebox_override(&"grabber", _make_grabber_stylebox())
	vbar.add_theme_stylebox_override(&"grabber_highlight", _make_grabber_stylebox())
	vbar.add_theme_stylebox_override(&"grabber_pressed", _make_grabber_stylebox())

	_rows = VBoxContainer.new()
	_rows.name = "Rows"
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", int(ROW_GAP))
	scroll.add_child(_rows)

	## 底部按钮：水平居中
	var button_row := HBoxContainer.new()
	button_row.name = "Buttons"
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override(&"separation", int(BUTTON_GAP))
	button_row.position = Vector2(MARGIN_X, LIST_BOTTOM + 6.0)
	button_row.size = Vector2(PANEL_SIZE.x - MARGIN_X * 2.0, BUTTON_HEIGHT)
	_panel.add_child(button_row)
	for option: StringName in _options:
		var button := _make_option_button(option)
		button_row.add_child(button)
		_buttons.append(button)


## 面板底板：挑战界面贴图原尺寸 1:1（自带灰石标题条 + 米黄板面 + 深棕边框）
func _make_panel_stylebox() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := load(PANEL_BG_PATH) as Texture2D
	if texture == null:
		style.texture = placeholder_texture()
		style.modulate_color = Color(0.93, 0.80, 0.58)
		return style
	style.texture = texture
	return style


## 列表最顶上那条横线：与行底分割线同款，随内容一起滚动
func _make_top_line() -> Control:
	var outer := MarginContainer.new()
	outer.add_theme_constant_override(&"margin_left", int(ROW_LINE_INSET_X))
	outer.add_theme_constant_override(&"margin_right", int(ROW_LINE_INSET_X))
	outer.add_theme_constant_override(&"margin_top", 0)
	var line := ColorRect.new()
	line.color = _line_color()
	line.custom_minimum_size = Vector2(0.0, ROW_LINE_HEIGHT)
	outer.add_child(line)
	return outer


## 分割线颜色（黑色粗线）
func _line_color() -> Color:
	return COLOR_LINE


## 底部按钮顶边
func _button_top() -> float:
	return LIST_BOTTOM + 6.0


## 列表底边
func _list_bottom() -> float:
	return LIST_BOTTOM


## 底部按钮：米黄木牌（选关界面同款），深棕文字
func _make_option_button(option: StringName) -> Button:
	var button := Button.new()
	button.name = "Button_%s" % String(option)
	button.text = str(Global.DAMAGE_STATS_OPTION_TEXTS.get(option, String(option)))
	button.custom_minimum_size = Vector2(BUTTON_MIN_WIDTH, BUTTON_HEIGHT)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 18)
	button.add_theme_color_override(&"font_color", Color(0.35, 0.20, 0.06))
	button.add_theme_color_override(&"font_hover_color", Color(0.45, 0.26, 0.08))
	button.add_theme_color_override(&"font_pressed_color", Color(0.25, 0.14, 0.04))
	button.add_theme_stylebox_override(&"normal", _make_wood_button_stylebox(1.0))
	button.add_theme_stylebox_override(&"hover", _make_wood_button_stylebox(1.12))
	button.add_theme_stylebox_override(&"pressed", _make_wood_button_stylebox(0.88))
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	button.pressed.connect(_on_option_pressed.bind(option))
	return button


## 米黄木牌按钮：9 宫格（左右 6、上下 6 不拉伸，保住圆角）
func _make_wood_button_stylebox(brightness: float) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := load(BUTTON_TEXTURE_PATH) as Texture2D
	if texture == null:
		style.texture = placeholder_texture()
		style.modulate_color = Color(0.93, 0.80, 0.58) * brightness
		return style
	style.texture = texture
	style.set_texture_margin(SIDE_LEFT, 6.0)
	style.set_texture_margin(SIDE_RIGHT, 6.0)
	style.set_texture_margin(SIDE_TOP, 6.0)
	style.set_texture_margin(SIDE_BOTTOM, 6.0)
	style.modulate_color = Color(brightness, brightness, brightness, 1.0)
	return style


## 滚动条滑块：深棕圆角条
func _make_grabber_stylebox() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.42, 0.24, 0.07, 0.6)
	style.set_corner_radius_all(4)
	style.content_margin_left = 3.0
	style.content_margin_right = 3.0
	return style


func placeholder_texture() -> Texture2D:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.93, 0.80, 0.58))
	return ImageTexture.create_from_image(image)
#endregion


#region 列表内容
func _fill_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()
	var stats := Global.get_damage_stats_sorted()
	if stats.is_empty():
		_rows.add_child(_make_empty_label())
		return
	## 最上面架一条行线（和行底分割线同款），随内容一起滚动
	_rows.add_child(_make_top_line())
	for entry: Dictionary in stats:
		_rows.add_child(_make_row(entry))

	var bonuses := Global.get_damage_stats_sorted(true)
	if bonuses.is_empty():
		return
	var heading := Label.new()
	heading.text = "辅助增伤（已计入总伤害）"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.custom_minimum_size.y = 42.0
	heading.add_theme_font_size_override(&"font_size", 20)
	heading.add_theme_color_override(&"font_color", COLOR_TEXT)
	_rows.add_child(heading)
	_rows.add_child(_make_top_line())
	for entry: Dictionary in bonuses:
		_rows.add_child(_make_row(entry, true))


func _make_row(entry: Dictionary, is_bonus := false) -> Control:
	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override(&"separation", 0)

	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 20)
	## 左右内缩用 MarginContainer 实现：内容整体右移
	var row_margin := MarginContainer.new()
	row_margin.add_theme_constant_override(&"margin_left", int(ROW_CONTENT_INSET_X))
	row_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_margin.add_child(row)
	wrapper.add_child(row_margin)

	## 左：卡面（没有卡面的来源留空位，保持每行文字对齐）
	var icon := _make_card_icon(int(entry["plant_type"]))
	if icon != null:
		row.add_child(icon)
	else:
		var blank := Control.new()
		blank.custom_minimum_size = Vector2(CARD_BASE_SIZE.x * CARD_SCALE, ROW_HEIGHT)
		blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(blank)

	## 右：名字 + 总伤害
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	text_box.add_theme_constant_override(&"separation", 2)
	row.add_child(text_box)

	var name_label := Label.new()
	name_label.text = str(entry["name"])
	name_label.add_theme_font_size_override(&"font_size", 26)
	name_label.add_theme_color_override(&"font_color", COLOR_TEXT)
	name_label.add_theme_color_override(&"font_outline_color", Color(1.0, 0.95, 0.82, 0.5))
	name_label.add_theme_constant_override(&"outline_size", 2)
	text_box.add_child(name_label)

	var value_label := Label.new()
	var caption := "增伤 +%s" if is_bonus else "总伤害：%s"
	value_label.text = caption % Global.format_damage_value(int(entry["value"]))
	value_label.add_theme_font_size_override(&"font_size", 24)
	value_label.add_theme_color_override(&"font_color", COLOR_AMOUNT)
	value_label.add_theme_color_override(&"font_outline_color", Color(1.0, 0.95, 0.82, 0.5))
	value_label.add_theme_constant_override(&"outline_size", 2)
	text_box.add_child(value_label)

	## 行底黑色分割线（左右各缩 ROW_LINE_INSET_X）
	var line := ColorRect.new()
	line.color = _line_color()
	line.custom_minimum_size = Vector2(0.0, ROW_LINE_HEIGHT)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line_margin := MarginContainer.new()
	line_margin.add_theme_constant_override(&"margin_left", int(ROW_LINE_INSET_X))
	line_margin.add_theme_constant_override(&"margin_right", int(ROW_LINE_INSET_X))
	line_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_margin.add_child(line)
	wrapper.add_child(line_margin)
	return wrapper


func _make_empty_label() -> Control:
	var label := Label.new()
	label.text = "本关还没有造成任何伤害"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(0.0, 120.0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", 24)
	label.add_theme_color_override(&"font_color", COLOR_TEXT_DIM)
	return label


## 用卡槽里同款卡面当图标（AllCards 里的卡面预制体已经拼好植物美术）
func _make_card_icon(plant_type: int) -> Control:
	if plant_type == Global.PlantType.Null:
		return null
	if not is_instance_valid(AllCards):
		return null
	var prefabs: Dictionary = AllCards.all_plant_card_prefabs
	if not prefabs.has(plant_type):
		return null
	var card: Node = prefabs[plant_type]
	if not is_instance_valid(card):
		return null
	var card_bg := card.get_node_or_null(^"CardBg") as TextureRect
	if card_bg == null:
		return null

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(CARD_BASE_SIZE.x * CARD_SCALE, ROW_HEIGHT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var icon := card_bg.duplicate() as TextureRect
	if icon == null:
		return null
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_right = 0.0
	icon.anchor_bottom = 0.0
	## 卡面在行内垂直居中：上下两条横线到卡面的距离一致（糖葫芦式对齐）
	icon.position = Vector2(0.0, (ROW_HEIGHT - CARD_BASE_SIZE.y * CARD_SCALE) * 0.5)
	icon.size = CARD_BASE_SIZE
	icon.scale = Vector2(CARD_SCALE, CARD_SCALE)
	holder.add_child(icon)
	return holder
#endregion


#region 交互
## 小小的弹出动画：淡入 + 从 0.94 缩到 1
func _play_appear_anim() -> void:
	_panel.pivot_offset = PANEL_SIZE * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_panel, ^"scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, ^"modulate:a", 1.0, 0.16)


func _on_option_pressed(option: StringName) -> void:
	for button: Button in _buttons:
		button.disabled = true
	Global.end_tree_pause(Global.E_PauseFactor.DamageStats)
	chosen.emit(option)
	queue_free()
#endregion
