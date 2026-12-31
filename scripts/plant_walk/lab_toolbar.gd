extends CanvasLayer

signal toggle_grid
signal toggle_brush
signal fit
signal undo
signal reset
signal leave

const Ground := preload("res://scripts/plant_walk/garden_ground.gd")
const GOLD := Color("#ffdc83")
const INK := Color("#152923")
const LEAF := preload("res://assets/image/Weather Station/SelectorScreen_Leaf3.png")
const WALL := "#"
var brush := "g"
var swatches := {}
var detail: Label
var hint: Label
var palette: HBoxContainer
var grid_button: Button
var edit_button: Button
var undo_button: Button
var reset_button: Button
var font := SystemFont.new()
var last_description := []


func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	var top := _strip(false, 50)
	var leaf := TextureRect.new()
	leaf.texture = LEAF
	leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	leaf.custom_minimum_size.x = 32
	top.add_child(leaf)
	_label(top, "玩法验证", 22, GOLD)
	detail = _label(top, "", 16, Color("#e8f3d6"))
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_button = _button(top, "网格  G", toggle_grid.emit)
	_button(top, "全景  F", fit.emit)
	edit_button = _button(top, "试铺  E", toggle_brush.emit)
	_button(top, "返回小游戏", leave.emit)
	var bottom := _strip(true, 38)
	hint = _label(bottom, "", 15, Color("#d9e8d3"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_button = _button(bottom, "撤销", undo.emit)
	reset_button = _button(bottom, "恢复原图", reset.emit)
	palette = _strip(true, 52, 38)
	palette.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	palette.add_theme_constant_override("separation", 6)
	for key in Ground.TYPES.keys() + [WALL]:
		if key == "D": # 推箱搭桥只在工坊提供。
			continue
		var b := _button(palette, "", choose.bind(key))
		b.toggle_mode = true
		b.button_group = group
		b.icon = Ground.preview(key) if key != WALL else null
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(45,40)
		b.tooltip_text = Ground.TYPES[key][0] if key != WALL else "红砖墙  B    左键砌墙，右键拆墙"
		b.add_theme_stylebox_override("normal", _style(INK, Color("#667369"), 3))
		b.add_theme_stylebox_override("pressed", _style(GOLD, GOLD, 3))
		b.add_theme_stylebox_override("hover", _style(Color.WHITE, Color.WHITE, 3))
		swatches[key] = b
	choose(brush)
	mode(false)


func _style(bg: Color, outline: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(6)
	s.set_border_width_all(1)
	s.border_color = outline
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = minf(pad,4)
	s.content_margin_bottom = minf(pad,4)
	return s


func _strip(bottom: bool, height: int, gap := 0) -> HBoxContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
	panel.offset_top = -height - gap if bottom else gap
	panel.offset_bottom = -gap if bottom else gap + height
	panel.add_theme_stylebox_override("panel", _style(Color("#11231ffa"), Color("#465d47"), 16))
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)
	return box


func _label(parent: Node, title: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _style(Color("#2e483e"),Color("#577660"),12))
	b.add_theme_stylebox_override("hover", _style(Color("#496544"),GOLD,12))
	b.add_theme_stylebox_override("pressed", _style(Color("#76542b"),GOLD,12))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


func wall_icon(texture: Texture2D, region: Rect2) -> void:
	var icon := AtlasTexture.new()
	icon.atlas = texture
	icon.region = region
	icon.filter_clip = true
	swatches[WALL].icon = icon


func choose(key: String) -> void:
	brush = key
	for k in swatches:
		swatches[k].set_pressed_no_signal(k == key)


func mode(editing: bool) -> void:
	palette.get_parent().visible = editing
	undo_button.visible = editing
	reset_button.visible = editing
	edit_button.text = "走动  E" if editing else "试铺  E"
	hint.text = "左键拖动铺设    右键取样    Ctrl+Z 撤销    Ctrl+Y 重做    离开关卡后还原" if editing else "WASD / 方向键移动      滚轮缩放      中键拖动      E 试铺      B 砌墙      Esc 返回"


func describe(key: String, cell: Vector2i, editing: bool, grid: bool, wall: bool, occupied: bool) -> void:
	var status := [key,cell,editing,grid,brush,wall,occupied]
	if last_description == status:
		return
	last_description = status
	grid_button.text = "隐藏网格  G" if grid else "显示网格  G"
	var info := "第 %d 行  %d 列    %s" % [cell.y+1,cell.x+1,Ground.TYPES[key][0]]
	if editing:
		var tool: String = "红砖墙" if brush == WALL else Ground.TYPES[brush][0]
		if wall:
			info += "  +  墙"
		elif occupied:
			info += "  ·  植物"
		detail.text = "    画笔  %s     ·     %s" % [tool, info]
		if brush == WALL:
			hint.text = "左键砌墙    右键拆墙    Ctrl+Z 撤销    Ctrl+Y 重做    E 试走    离开后还原"
		else:
			hint.text = "左键铺地    右键取样    B 砌墙    Ctrl+Z 撤销    Ctrl+Y 重做    离开后还原"
	else:
		detail.text = "    %s     ·     移速 %d%%" % [info, roundi(Ground.TYPES[key][4]*100)]
