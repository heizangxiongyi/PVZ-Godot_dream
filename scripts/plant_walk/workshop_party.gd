extends RefCounted
## 侧栏与编队页复用同一套头像。修改只发生在候选名单，确认后才替换出战小队。
const Cast := preload("res://scripts/plant_walk/workshop_cast.gd")
const ATLAS := preload("res://scenes/plant_walk/workshop_faces.res")
const GOLD := Color("#ffe08d")
var ui
var strip: VBoxContainer
var slots: Array[Button] = []
var counters: Array[Label] = []
var pics := {}
var pending: Array[String] = []
var chosen := 0
var heads: Array[Button] = []
var roster := {}
var note: Label


func _tint(id: String) -> Color:
	return Color(Cast.CARDS[id][3])


func _portrait(id: String) -> AtlasTexture:
	if not pics.has(id):
		var i := Cast.CARDS.keys().find(id)
		var face := AtlasTexture.new()
		face.atlas = ATLAS
		face.region = Rect2(192*(i%4),192*(i/4),192,192)
		face.filter_clip = true
		pics[id] = face
	return pics[id]


func _tag(parent: Button, title: String, size_px: int, position: Vector2, area: Vector2, color: Color) -> Label:
	var label: Label = ui._label(parent,title,size_px,color)
	label.position = position
	label.size = area
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_constant_override("outline_size",4)
	label.add_theme_color_override("font_outline_color",Color("#0b1b1e"))
	return label


func _frame(button: Button,id: String,selected: bool,dim := false) -> void:
	var tone := _tint(id)
	var fill := Color("#17362d").lerp(tone,0.09 if not selected else 0.28)
	var rim := GOLD if selected else tone.darkened(0.38 if not dim else 0.66)
	var frame: StyleBoxFlat = ui._style(fill,rim,4)
	frame.set_corner_radius_all(11)
	frame.set_border_width_all(3 if selected else 1)
	frame.shadow_size = 5 if selected else 2
	frame.shadow_color = Color("#ffe98555") if selected else Color("#04100c77")
	button.add_theme_stylebox_override("normal",frame)
	var over := frame.duplicate() as StyleBoxFlat
	over.bg_color = fill.lightened(0.13)
	over.border_color = GOLD
	button.add_theme_stylebox_override("hover",over)
	button.add_theme_stylebox_override("pressed",over)
	button.icon = _portrait(id)
	button.tooltip_text = "  ".join([Cast.CARDS[id][0],Cast.CARDS[id][2]])


func build(toolbar) -> void:
	ui = toolbar
	strip = VBoxContainer.new()
	ui.add_child(strip)
	strip.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	strip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	strip.grow_vertical = Control.GROW_DIRECTION_BOTH
	strip.offset_top = -187
	strip.offset_bottom = 199
	strip.offset_left = -104
	strip.offset_right = -14
	strip.add_theme_constant_override("separation",8)
	for i in 4:
		var button: Button = ui._action(strip,"","slot_"+str(i))
		button.custom_minimum_size = Vector2(90,79)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width",54)
		_tag(button,str(i+1),15,Vector2(3,1),Vector2(16,22),GOLD)
		_tag(button,"",13,Vector2(0,55),Vector2(90,21),Color.WHITE)
		var clock := _tag(button,"",17,Vector2(0,18),Vector2(90,30),GOLD)
		counters.append(clock)
		slots.append(button)
	var edit: Button = ui._action(strip,"编队 Q","party")
	edit.add_theme_color_override("font_color",GOLD)
	edit.custom_minimum_size.y = 34


func refresh(team: Array, selected: int) -> void:
	for i in 4:
		var id: String = team[i]
		var button := slots[i]
		_frame(button,id,i == selected)
		var caption := button.get_child(1) as Label
		caption.text = Cast.CARDS[id][0]
		caption.add_theme_color_override("font_color",GOLD if i == selected else Color("#ebf5e1"))
		counters[i].text = ""


func update_timers(team: Array, cast: Cast) -> void:
	for i in 4:
		var time := cast.cooldown(team[i])
		var value := str(ceili(time))+"s" if time>0 else ""
		if value != counters[i].text:
			counters[i].text = value


func show_party(dialog,team: Array,active: int) -> void:
	dialog._begin("party")
	dialog._heading("四人小队")
	pending.assign(team)
	heads.clear()
	roster.clear()
	var positions: HBoxContainer = dialog._row()
	for i in 4:
		var b: Button = ui._button(positions,"",_focus.bind(i))
		b.custom_minimum_size = Vector2(156,55)
		b.add_theme_constant_override("icon_max_width",46)
		b.add_theme_font_size_override("font_size",15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heads.append(b)
	note = dialog._text("",GOLD)
	var row: HBoxContainer
	for id: String in Cast.CARDS:
		if roster.size()%4 == 0:
			row = dialog._row()
		var b: Button = ui._button(row,"",_pick.bind(id))
		b.custom_minimum_size = Vector2(156,72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_constant_override("icon_max_width",51)
		_tag(b,Cast.CARDS[id][0],15,Vector2(56,12),Vector2(94,22),Color.WHITE)
		_tag(b,Cast.CARDS[id][2],12,Vector2(54,36),Vector2(98,21),_tint(id))
		_tag(b,"",12,Vector2(0,0),Vector2(22,20),GOLD)
		roster[id] = b
	dialog._text("1～4 切人    鼠标转向    右键瞄准    左键连发    樱桃右键引爆")
	var footer: HBoxContainer = dialog._row()
	dialog._link(footer,"恢复默认","party_default")
	dialog._link(footer,"取消","close")
	var confirm: Button = dialog._link(footer,"确认编队","party_save")
	confirm.add_theme_color_override("font_color",GOLD)
	_focus(active)


func _focus(index: int) -> void:
	chosen = index
	for i in 4:
		var id := pending[i]
		var b := heads[i]
		b.text = "%d  %s" % [i+1,Cast.CARDS[id][0]]
		_frame(b,id,i==chosen)
	note.text = "正在更换第 %d 位    先点上方队位，再点下方角色。选择已上阵角色会交换位置。" % (chosen+1)
	for id: String in roster:
		var i := pending.find(id)
		var button: Button = roster[id]
		_frame(button,id,i==chosen,i<0)
		button.get_child(2).text = str(i+1) if i>=0 else ""


func defaults() -> void:
	pending.assign(Cast.DEFAULT)
	_focus(0)


func _pick(id: String) -> void:
	var previous := pending.find(id)
	if previous >= 0:
		pending[previous] = pending[chosen]
	pending[chosen] = id
	_focus((chosen+1)%4)
