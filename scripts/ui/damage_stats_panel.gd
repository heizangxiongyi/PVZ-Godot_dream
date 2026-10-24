extends CanvasLayer
## 关卡伤害统计面板
##
## 关卡结束（胜利）或从菜单退出关卡时弹出，把本关各来源（植物 / 锤子 / 其他）
## 累计造成的伤害从高到低列出来。
##
## 数据来自 `Global.damage_stats`，记账点是 `HpComponentZombie.Hp_loss()`：
## 记的是「这一发打进来的伤害」，和伤害飘字同源，所以总和 = 玩家看到的数字之和。
##
## 用法：
##   var choice := await Global.show_damage_stats_panel([Global.DAMAGE_STATS_OPTION_RESTART, Global.DAMAGE_STATS_OPTION_MAIN_MENU])
## 面板自己负责暂停，关掉再解开（调用方不用管暂停状态）

## 玩家点了哪个按钮，参数是选项 key（见 Global.DAMAGE_STATS_OPTION_*）
signal chosen(option: StringName)

const PVZ_THEME_PATH := "res://data/PVZ_theme.tres"
## 石框（图鉴/结算用的那种灰色石头边）
## 原图 combined_result.png 四周有透明边（左19 上11 右11 下4），9 宫格绘制时框会内缩
## 一圈（866×520 的 rect 只画出 824×488），所以用脚本 scratch/rebuild_stone.py
## 裁掉透明边后重合成同尺寸同边距的版本，框外沿才贴满 rect
const PANEL_TEXTURE_PATH := "res://assets/image/ui/ui_main_game_menu/UI_BG/combined_result_panel.png"
## 棕色木框：图鉴入口那个粗框，从 Almanac_IndexBack.jpg 裁出来的
const PANEL_TEXTURE_WOOD_PATH := "res://assets/image/Almanac/Almanac_PlantWindow.png"
## 按钮底（灰紫色小石头按钮）
const BUTTON_TEXTURE_PATH := "res://assets/image/ui/ui_main_game_menu/UI_BG/button_BG.png"

## 面板尺寸（UI 按 1066×600 设计分辨率排）
const PANEL_SIZE := Vector2(866.0, 520.0)
## 石框贴图 350×280：内部深色衬里实测在 x 50~296、y 45~175，
## 下面还有 80px 石座 + 24px 投影。9 宫格切在内衬边界上，
## 边框/石座 1:1 不缩放，只有中间的内衬被拉大。
## 石框贴图 866×520：9 宫格边距与木框完全一致，两种风格外沿/边框厚度对得上
const STONE_MARGIN_LR := 36.0
const STONE_MARGIN_RIGHT := 36.0
const STONE_MARGIN_TOP := 30.0
const STONE_MARGIN_BOTTOM := 103.0
## 标题贴在石框上沿内侧（不压在边框上）
const TITLE_TOP := 52.0
const TITLE_HEIGHT := 50.0
## 内衬底边 y，列表和关闭按钮都在它上面排
const INTERIOR_BOTTOM := PANEL_SIZE.y - STONE_MARGIN_BOTTOM
const MARGIN_X := 34.0
## 行高 / 卡面：列表可视高度 311px，4 行（4×74 + 4 条线×2 + 3 间隙×2 = 310）刚好铺满
const ROW_HEIGHT := 74.0
const ROW_GAP := 2.0
## 内容超出时，底部这么多像素渐隐进内衬色（否则滚动的半行会被内衬底边硬切，像穿帮）
const BOTTOM_FADE_HEIGHT := 18.0
## 行内容（卡面图标 + 文字）整体右移，让卡面不贴内衬左边缘
const ROW_CONTENT_INSET_X := 35.0
## 行分割线左右各内缩，比列表窄一点
const ROW_LINE_INSET_X := 30.0
## 卡面原始尺寸是 50×70，放大 1.2 倍放进 60×84 的位置
const CARD_BASE_SIZE := Vector2(50.0, 70.0)
const CARD_SCALE := 1.0

const COLOR_TEXT := Color(1.0, 0.97, 0.86)
const COLOR_TEXT_DIM := Color(1.0, 0.93, 0.72)
const COLOR_AMOUNT := Color(1.0, 0.84, 0.42)
const COLOR_LINE := Color(0.86, 0.82, 0.70, 0.35)

## 棕色木框那套的配色（对齐原版选卡木板 / 图鉴框）
const WOOD_LINE_COLOR := Color(0.95, 0.80, 0.55, 0.45)
const WOOD_BUTTON_COLOR := Color(0.545, 0.290, 0.114)
const WOOD_BUTTON_EDGE := Color(0.749, 0.478, 0.251)
const WOOD_BUTTON_TEXT := Color(0.361, 0.902, 0.243)
## 木框贴图 866×520（脚本 scratch/rebuild_wood.py 按参考比例合成，1:1 使用）
## 边距 36/36/30/103 对齐石框参考图的 19:23:23:65（上:左:右:下）
const WOOD_MARGIN_LEFT := 36.0
const WOOD_MARGIN_RIGHT := 36.0
const WOOD_MARGIN_TOP := 30.0
const WOOD_MARGIN_BOTTOM := 103.0

## 底部按钮
const BUTTON_MIN_WIDTH := 128.0
const BUTTON_HEIGHT := 44.0
const BUTTON_GAP := 24.0

var _theme: Theme
var _panel: Control
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _buttons: Array[Button] = []
## 要显示哪些按钮，由调用方在 add_child 之前通过 setup_options() 决定
var _options: Array = [Global.DAMAGE_STATS_OPTION_CLOSE]
## 美术风格，同样在 add_child 之前通过 setup_style() 决定
var _panel_style: Global.E_DamagePanelStyle = Global.E_DamagePanelStyle.STONE


## 设置底部按钮（必须在 add_child 之前调用，_ready() 里就要按它建按钮）
func setup_options(options: Array) -> void:
	if options.is_empty():
		_options = [Global.DAMAGE_STATS_OPTION_CLOSE]
		return
	_options = options.duplicate()


## 设置美术风格（必须在 add_child 之前调用）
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
	_add_bottom_fade_if_overflow()


## 内容装不下时，在列表底部盖一层从透明到内衬色的渐变：
## 否则滚动的半行会被内衬底边硬切，看着像内容溢出到了边框上
func _add_bottom_fade_if_overflow() -> void:
	## 等一帧拿到布局后的真实高度
	await get_tree().process_frame
	if not is_instance_valid(_scroll) or not is_instance_valid(_rows):
		return
	if _rows.size.y <= _scroll.size.y:
		return
	var tex := _make_vertical_fade_texture()
	var fade := TextureRect.new()
	fade.name = "BottomFade"
	fade.texture = tex
	## 颜色靠 modulate 染：白色 RGB 在任何颜色空间都是 1，不会像直接写像素那样算偏
	fade.modulate = _inner_color()
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	## 不加这句 size 会被纹理自身的 64px 高度顶住，渐变会伸到底部边框上
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.position = Vector2(MARGIN_X, _list_bottom() - BOTTOM_FADE_HEIGHT)
	fade.size = Vector2(PANEL_SIZE.x - MARGIN_X * 2.0, BOTTOM_FADE_HEIGHT)
	_panel.add_child(fade)


## "上透明 → 下不透明"的白色竖向渐变；颜色由调用方 modulate
func _make_vertical_fade_texture() -> ImageTexture:
	var height := 64
	var img := Image.create(1, height, false, Image.FORMAT_RGBA8)
	for y in range(height):
		img.set_pixel(0, y, Color(1.0, 1.0, 1.0, float(y) / float(height - 1)))
	return ImageTexture.create_from_image(img)


## 内衬底色（渐隐用它，才融得进去）—— 直接取贴图内衬的 sRGB 值
func _inner_color() -> Color:
	if _panel_style == Global.E_DamagePanelStyle.WOOD:
		return Color8(107, 48, 18)
	return Color8(34, 36, 52)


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
	if _panel_style == Global.E_DamagePanelStyle.WOOD:
		_panel.add_theme_stylebox_override(&"panel", _make_wood_stylebox())
	else:
		_panel.add_theme_stylebox_override(&"panel", _make_stone_stylebox())
	root.add_child(_panel)

	## 标题
	var title := Label.new()
	title.name = "Title"
	title.text = "伤害统计"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 34)
	title.add_theme_color_override(&"font_color", COLOR_TEXT)
	title.add_theme_color_override(&"font_outline_color", Color(0.08, 0.07, 0.05))
	title.add_theme_constant_override(&"outline_size", 6)
	title.position = Vector2(0.0, TITLE_TOP)
	title.size = Vector2(PANEL_SIZE.x, TITLE_HEIGHT)
	_panel.add_child(title)

	## 列表
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.name = "Scroll"
	scroll.position = Vector2(MARGIN_X, TITLE_TOP + TITLE_HEIGHT + 4.0)
	scroll.size = Vector2(PANEL_SIZE.x - MARGIN_X * 2.0, _list_bottom() - scroll.position.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_panel.add_child(scroll)
	## 滚动条换成和面板同色的细条：默认那条白灰条太出戏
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

	## 底部按钮：按 _options 生成，整体横向居中摆在底部
	var button_row := HBoxContainer.new()
	button_row.name = "Buttons"
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override(&"separation", int(BUTTON_GAP))
	button_row.position = Vector2(0.0, _button_top())
	button_row.size = Vector2(PANEL_SIZE.x, BUTTON_HEIGHT)
	_panel.add_child(button_row)
	for option: StringName in _options:
		var button := _make_option_button(option)
		button_row.add_child(button)
		_buttons.append(button)


## 按钮顶边：石框摆在下方石座上，木框坐在最粗的下边框正中
func _button_top() -> float:
	if _panel_style == Global.E_DamagePanelStyle.WOOD:
		return PANEL_SIZE.y - WOOD_MARGIN_BOTTOM + (WOOD_MARGIN_BOTTOM - BUTTON_HEIGHT) * 0.5
	return INTERIOR_BOTTOM + 18.0


## 列表底边：两种风格都直接顶到内衬下沿（下方厚边整块算下边缘，中间不许留空）
func _list_bottom() -> float:
	return INTERIOR_BOTTOM


## 单个底部按钮（石框版＝灰紫石头底，木框版＝棕色底绿字）
func _make_option_button(option: StringName) -> Button:
	var button := Button.new()
	button.name = "Button_%s" % String(option)
	button.text = str(Global.DAMAGE_STATS_OPTION_TEXTS.get(option, String(option)))
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(BUTTON_MIN_WIDTH, BUTTON_HEIGHT)
	button.add_theme_font_size_override(&"font_size", 22)
	if _panel_style == Global.E_DamagePanelStyle.WOOD:
		button.add_theme_color_override(&"font_color", WOOD_BUTTON_TEXT)
		button.add_theme_color_override(&"font_hover_color", WOOD_BUTTON_TEXT.lightened(0.2))
		button.add_theme_color_override(&"font_pressed_color", WOOD_BUTTON_TEXT.darkened(0.15))
		button.add_theme_color_override(&"font_outline_color", Color(0.12, 0.05, 0.02))
		button.add_theme_constant_override(&"outline_size", 4)
		button.add_theme_stylebox_override(&"normal", _make_wood_button_stylebox(1.0))
		button.add_theme_stylebox_override(&"hover", _make_wood_button_stylebox(1.15))
		button.add_theme_stylebox_override(&"pressed", _make_wood_button_stylebox(0.85))
		button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
		button.pressed.connect(_on_option_pressed.bind(option))
		return button
	button.add_theme_color_override(&"font_color", Color(0.13, 0.12, 0.16))
	button.add_theme_color_override(&"font_hover_color", Color(0.05, 0.05, 0.08))
	button.add_theme_color_override(&"font_pressed_color", Color(0.05, 0.05, 0.08))
	var normal := _make_button_stylebox()
	var hover := _make_button_stylebox()
	hover.modulate_color = Color(1.12, 1.12, 1.12)
	var pressed := _make_button_stylebox()
	pressed.modulate_color = Color(0.86, 0.86, 0.88)
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	button.pressed.connect(_on_option_pressed.bind(option))
	return button


## 木框：选卡木板，9 宫格拉伸（边框/木纹边角不跟着变形）
func _make_wood_stylebox() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := load(PANEL_TEXTURE_WOOD_PATH) as Texture2D
	if texture == null:
		return _stylebox_from_flat(Color(0.361, 0.165, 0.055))
	style.texture = texture
	style.set_texture_margin(SIDE_LEFT, WOOD_MARGIN_LEFT)
	style.set_texture_margin(SIDE_RIGHT, WOOD_MARGIN_RIGHT)
	style.set_texture_margin(SIDE_TOP, WOOD_MARGIN_TOP)
	style.set_texture_margin(SIDE_BOTTOM, WOOD_MARGIN_BOTTOM)
	return style


## 木框按钮：棕色底 + 亮棕边
func _make_wood_button_stylebox(brightness: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = WOOD_BUTTON_COLOR * brightness
	style.border_color = WOOD_BUTTON_EDGE * brightness
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style


## 滚动条滑块：和面板同色系的圆角条
func _make_grabber_stylebox() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if _panel_style == Global.E_DamagePanelStyle.WOOD:
		style.bg_color = Color(0.95, 0.78, 0.48, 0.75)
	else:
		style.bg_color = Color(1.0, 1.0, 1.0, 0.45)
	style.set_corner_radius_all(4)
	style.content_margin_left = 3.0
	style.content_margin_right = 3.0
	return style


## 石框：9 宫格拉伸，边框不变形
func _make_stone_stylebox() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := load(PANEL_TEXTURE_PATH) as Texture2D
	if texture == null:
		## 兜底：贴图缺失时给一块纯色，至少不崩
		return _stylebox_from_flat(Color(0.22, 0.23, 0.30))
	style.texture = texture
	## 9 宫格切在内衬边界：边框与石座保持原像素，不随面板拉伸
	style.set_texture_margin(SIDE_LEFT, STONE_MARGIN_LR)
	style.set_texture_margin(SIDE_RIGHT, STONE_MARGIN_RIGHT)
	style.set_texture_margin(SIDE_TOP, STONE_MARGIN_TOP)
	style.set_texture_margin(SIDE_BOTTOM, STONE_MARGIN_BOTTOM)
	return style


## 按钮底：9 宫格拉伸
func _make_button_stylebox() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	var texture := load(BUTTON_TEXTURE_PATH) as Texture2D
	if texture == null:
		return _stylebox_from_flat(Color(0.42, 0.42, 0.50))
	style.texture = texture
	style.set_texture_margin(SIDE_LEFT, 10.0)
	style.set_texture_margin(SIDE_RIGHT, 10.0)
	style.set_texture_margin(SIDE_TOP, 8.0)
	style.set_texture_margin(SIDE_BOTTOM, 8.0)
	return style


## 贴图缺失时的纯色兜底
func _stylebox_from_flat(color: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = placeholder_texture()
	style.modulate_color = color
	return style


func placeholder_texture() -> Texture2D:
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.32, 0.33, 0.40))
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
	for entry: Dictionary in stats:
		_rows.add_child(_make_row(entry))


func _make_row(entry: Dictionary) -> Control:
	var wrapper := VBoxContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override(&"separation", 0)

	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override(&"separation", 16)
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
	name_label.add_theme_font_size_override(&"font_size", 28)
	name_label.add_theme_color_override(&"font_color", COLOR_TEXT)
	name_label.add_theme_color_override(&"font_outline_color", Color(0.08, 0.07, 0.05))
	name_label.add_theme_constant_override(&"outline_size", 5)
	text_box.add_child(name_label)

	var value_label := Label.new()
	value_label.text = "总伤害：%s" % Global.format_damage_value(int(entry["value"]))
	value_label.add_theme_font_size_override(&"font_size", 24)
	value_label.add_theme_color_override(&"font_color", COLOR_AMOUNT)
	value_label.add_theme_color_override(&"font_outline_color", Color(0.08, 0.07, 0.05))
	value_label.add_theme_constant_override(&"outline_size", 4)
	text_box.add_child(value_label)

	## 行底分割线（左右各缩 ROW_LINE_INSET_X）
	var line := ColorRect.new()
	line.color = WOOD_LINE_COLOR if _panel_style == Global.E_DamagePanelStyle.WOOD else COLOR_LINE
	line.custom_minimum_size = Vector2(0.0, 2.0)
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
	icon.position = Vector2.ZERO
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
