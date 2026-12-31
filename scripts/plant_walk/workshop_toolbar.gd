extends "res://scripts/plant_walk/lab_toolbar.gd"

signal command(action: String)
const Props := preload("res://scripts/plant_walk/workshop_props.gd")
const Wiring := preload("res://scripts/plant_walk/workshop_wiring.gd")
const Stamp := preload("res://scripts/plant_walk/workshop_stamp.gd")
const TOOLS := {
	"spawn":"出生点", "goal":"终点", "box":"木箱",
	"bush":"灌木丛", "dry_bush":"枯灌木",
	"plate1":"压板 1", "lever1":"开关 1", "gate1":"闸门 1",
	"plate2":"压板 2", "lever2":"开关 2", "gate2":"闸门 2",
}
const Radio := preload("res://scripts/plant_walk/workshop_radio.gd")
var radio := Radio.new()
var radio_mode := false
var part_bar: HBoxContainer
var part_buttons := {}
var part_key := "and_g"
var part_mode := false
var part_direction: Button
var inspection := ""
var cable_bar: HBoxContainer
var wire_channel := 1
var wire_choices: Array[Button] = []
var wire_info: Label
var transforms: HBoxContainer
var stamp_size: Label
var layer_mode: Button
var stamp_hint := ""
var title: Label
var test_actions: HBoxContainer
var editor_actions: HBoxContainer
var object_mode := true
var layer_button: Button
var tools := {}
var notice := 0.0
var tool := "brush"
var channel_lights: Array[Label] = []
var play_hint := ""
var play_stats := ""


func _ready() -> void:
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
	var top := _strip(false,50)
	var leaf := TextureRect.new()
	leaf.texture = LEAF
	leaf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	leaf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	leaf.custom_minimum_size.x = 27
	top.add_child(leaf)
	title = _label(top,"花园工坊",19,GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail = _label(top,"",15,Color("#e3efd7"))
	_action(top,"地图册","library")
	_action(top,"保存","save")
	grid_button = _button(top,"网格 G",toggle_grid.emit)
	_button(top,"全景 F",fit.emit)
	edit_button = _button(top,"编辑 E",toggle_brush.emit)
	edit_button.add_theme_stylebox_override("normal",_style(Color("#8e5826"),GOLD,12))
	_button(top,"返回",leave.emit)

	var bottom := _strip(true,38)
	hint = _label(bottom,"",15,Color("#e7f4d6"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	test_actions = _group(bottom)
	for channel in [1,2]:
		var light := _label(test_actions,"",15,GOLD)
		channel_lights.append(light)
	_action(test_actions,"撤回 Ctrl+Z","backstep")
	_action(test_actions,"重试 R","retry")
	_action(test_actions,"帮助","help")
	editor_actions = _group(bottom)
	editor_actions.add_theme_constant_override("separation",5)
	for pair in [["画笔","brush"],["矩形","rect"],["填充","fill"],["框选","select"],["布线 C","wire"],["逻辑 L","logic"],["无线 T","radio"]]:
		tools[pair[1]] = _action(editor_actions,pair[0],pair[1])
	_action(editor_actions,"图纸库","plans")
	_action(editor_actions,"尺寸","resize")
	undo_button = _button(editor_actions,"撤回",undo.emit)
	undo_button.tooltip_text = "撤回上一笔编辑    Ctrl+Z"
	_action(editor_actions,"重做","redo")
	_action(editor_actions,"帮助","help")

	palette = _strip(true,52,38)
	palette.alignment = BoxContainer.ALIGNMENT_CENTER
	palette.add_theme_constant_override("separation",5)
	layer_button = _action(palette,"切换到地形","layer")
	for key in Ground.TYPES.keys()+[WALL]+TOOLS.keys():
		var prop := TOOLS.has(key)
		var b := _button(palette,TOOLS[key] if prop else "",choose.bind(key))
		b.toggle_mode = true
		if prop:
			b.icon = Props.icon(key)
			b.add_theme_constant_override("icon_max_width",25)
			b.add_theme_font_size_override("font_size",13)
		else:
			b.icon = Ground.preview(key) if key != WALL else null
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(79 if prop else 40,40)
		b.tooltip_text = tool_name(key)
		if key == "D":
			b.tooltip_text = "深水    冰豌豆可以结冰，推入木箱可搭桥。"
			var depth := _label(b,"深",16,Color.WHITE)
			depth.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			depth.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			depth.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			depth.mouse_filter = Control.MOUSE_FILTER_IGNORE
			depth.add_theme_constant_override("outline_size",4)
			depth.add_theme_color_override("font_outline_color",Color("#12345e"))
		b.add_theme_stylebox_override("normal",_style(INK,Color("#627a68"),3))
		b.add_theme_stylebox_override("pressed",_style(Color("#715029"),GOLD,3))
		b.add_theme_stylebox_override("hover",_style(Color("#48614d"),Color.WHITE,3))
		swatches[key] = b
	transforms = _strip(true,52,38)
	transforms.alignment = BoxContainer.ALIGNMENT_CENTER
	stamp_size = _label(transforms,"",17,GOLD)
	for pair in [["左转 Q","ccw"],["右转 R","rotate"],["左右镜像 H","flip_h"],["上下镜像 V","flip_v"],["还原","reset_stamp"]]:
		_action(transforms,pair[0],pair[1]).custom_minimum_size.y = 36
	layer_mode = _action(transforms,"整块覆盖","paste_layer")
	layer_mode.custom_minimum_size = Vector2(112,36)
	layer_mode.tooltip_text = "点击切换整块覆盖、只铺地面、叠加建筑、只铺导线"
	layer_mode.add_theme_color_override("font_color",GOLD)
	var archive := _action(transforms,"存为图纸","file_plan")
	archive.custom_minimum_size.y = 36
	archive.add_theme_stylebox_override("normal",_style(Color("#755020"),GOLD,12))
	_action(transforms,"结束 Esc","brush").custom_minimum_size.y = 36
	cable_bar = _strip(true,52,38)
	for number in [1,2]:
		var b := _action(cable_bar,"1    金线" if number == 1 else "2    蓝线","wire"+str(number))
		b.add_theme_color_override("font_color",Wiring.color(number))
		b.custom_minimum_size = Vector2(98,36)
		wire_choices.append(b)
	wire_info = _label(cable_bar,"",15,Color("#e7f4d6"))
	wire_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wire_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wire_info.clip_text = true
	wire_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var link := _action(cable_bar,"一键接线","autowire")
	link.tooltip_text = "将当前颜色的端点连成一组。多条独立电路请手动接线。"
	var clear := _action(cable_bar,"清除本色","unwire")
	clear.tooltip_text = "移除该色全部导线。没有无线设备时恢复同号联动。Ctrl+Z 撤回"
	_action(cable_bar,"接线说明","wiring_help")
	_action(cable_bar,"完成 C","brush")
	part_bar = _strip(true,52,38)
	part_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	part_bar.add_theme_constant_override("separation",7)
	_action(part_bar,"机关栏","parts_exit")
	for kind: String in Wiring.PARTS:
		var b := _button(part_bar,Wiring.PARTS[kind][0],_pick_part.bind(kind))
		b.toggle_mode = true
		b.add_theme_constant_override("icon_max_width",32)
		b.custom_minimum_size = Vector2(99,38)
		b.tooltip_text = Wiring.PARTS[kind][1]
		part_buttons[kind] = b
	part_direction = _action(part_bar,"金入蓝出  X","reverse_part")
	part_direction.tooltip_text = "交换画笔的输入和输出颜色，再点击地图放置或替换"
	part_direction.custom_minimum_size.x = 130
	_action(part_bar,"元件说明","logic_help")
	radio.build(self)
	select_wire(1)
	choose("box")
	mode(false)


func _pick_part(kind: String) -> void:
	choose(kind+part_key.right(2))


func _show_parts(key: String) -> void:
	part_key = key
	var input := 1 if key.ends_with("_g") else 2
	part_direction.text = Wiring.direction(key)+"  X"
	part_direction.add_theme_color_override("font_color",Wiring.color(input))
	for kind: String in part_buttons:
		var btn: Button = part_buttons[kind]
		var selected := kind == key.get_slice("_",0)
		btn.icon = Props.icon(kind+key.right(2))
		btn.set_pressed_no_signal(selected)
		btn.add_theme_stylebox_override("pressed",_style(Color("#655126") if input==1 else Color("#125080"),Wiring.color(input),9))


func select_wire(channel: int) -> void:
	wire_channel = channel
	for i in 2:
		var selected := channel == i+1
		var fill := Color("#725020") if i == 0 else Color("#135480")
		wire_choices[i].add_theme_stylebox_override("normal",_style(
			fill if selected else INK,Wiring.color(i+1) if selected else Color("#577660"),10))
	notice = 0.0


func wire_summary(info: Dictionary) -> void:
	wire_info.text = info.summary
	wire_info.tooltip_text = info.summary
	var warning: bool = not info.missing.is_empty() or not info.cut.is_empty() or not info.faults.is_empty()
	wire_info.add_theme_color_override("font_color",Color("#ffbd8a") if warning else Color("#e7f4d6"))


func _action(parent: Node, caption: String, action: String) -> Button:
	return _button(parent,caption,command.emit.bind(action))


func _group(parent: Control) -> HBoxContainer:
	var g := HBoxContainer.new()
	g.add_theme_constant_override("separation",7)
	parent.add_child(g)
	return g


func tool_name(key: String) -> String:
	if key == WALL:
		return "红砖墙"
	if Radio.is_radio(key):
		return Radio.title(key)+" "+str(int(key.right(2)))+" 档"
	if Wiring.is_part(key):
		return Wiring.part_title(key)
	return TOOLS[key] if TOOLS.has(key) else Ground.TYPES[key][0]


func choose(key: String) -> void:
	super.choose(key)
	part_mode = Wiring.is_part(key)
	if part_mode:
		_show_parts(key)
	radio_mode = Radio.is_radio(key)
	if radio_mode:
		radio.select_key(key)
	object_mode = TOOLS.has(key) or part_mode or radio_mode
	layer_button.text = "切换到地形" if object_mode else "切换到机关"
	for k in swatches:
		swatches[k].visible = TOOLS.has(k) == object_mode
	if tool in ["paste","select","wire"] or object_mode or (tool == "fill" and key == WALL):
		command.emit("brush")
	notice = 0.0


func show_stamp(size: Vector2i, layer: Stamp.Layer) -> void:
	stamp_size.text = "选区  %d × %d" % [size.x,size.y]
	layer_mode.text = Stamp.MODES[layer]
	layer_mode.tooltip_text = "点击切换为「%s」" % Stamp.MODES[(layer+1)%Stamp.MODES.size()]
	stamp_hint = ["覆盖全部图层","保留建筑和导线","叠加建筑和导线","只叠加导线"][layer]
	notice = 0.0


func set_tool(value: String) -> void:
	tool = value
	var in_editor := editor_actions.visible
	cable_bar.get_parent().visible = in_editor and tool == "wire"
	var palette_mode := in_editor and tool not in ["paste","wire"]
	part_bar.get_parent().visible = palette_mode and part_mode
	radio.bar.get_parent().visible = palette_mode and radio_mode
	palette.get_parent().visible = palette_mode and not part_mode and not radio_mode
	transforms.get_parent().visible = in_editor and tool == "paste"
	for key in tools:
		var on: bool = key == tool or (key == "select" and tool == "paste")
		if part_mode and tool == "brush":
			on = key == "logic"
		if radio_mode and tool == "brush":
			on = key == "radio"
		tools[key].add_theme_color_override("font_color",GOLD if on else Color.WHITE)
	notice = 0.0


func mode(editing: bool) -> void:
	test_actions.visible = not editing
	editor_actions.visible = editing
	set_tool(tool)
	edit_button.text = "试玩 E" if editing else "编辑 E"
	notice = 0.0


func report(text: String, seconds := 2.8) -> void:
	hint.text = text
	hint.tooltip_text = text
	notice = seconds


func circuit(rules, objects: Dictionary) -> void:
	var kinds := objects.values()
	var indicators := PackedStringArray()
	for pos: Vector2i in objects:
		var key: String = objects[pos]
		if not key.begins_with("count_") and not key.begins_with("delay_"):
			continue
		var state: Dictionary = rules.logic_at(pos)
		if not state.is_empty() and state.error.is_empty():
			var counter := key.begins_with("count_")
			indicators.append(("计数 %d/3" if counter else "延时 %d/2") % state.value)
		if indicators.size() == 2:
			break
	if rules.has_radio():
		var transmitting := {}
		var frequencies := {}
		for pos: Vector2i in objects:
			if not Radio.is_radio(objects[pos]):
				continue
			var info: Dictionary = rules.radio_at(pos)
			frequencies[info.band] = true
			if info.active and info.tx:
				transmitting[info.band] = true
		if frequencies.size() == 1:
			indicators.append("无线 %d 档 · %s" % [frequencies.keys()[0],"发射中" if transmitting.size() else "待机"])
		elif transmitting.is_empty():
			indicators.append("无线待机")
		elif transmitting.size() <= 2:
			var numbers := transmitting.keys()
			numbers.sort()
			indicators.append("发射中  %s 档" % "、".join(numbers.map(func(n): return str(n))))
		else:
			indicators.append("%d 个档位发射中" % transmitting.size())
	for i in 2:
		var light := channel_lights[i]
		var number := str(i+1)
		light.visible = rules.wired(i+1) or kinds.has("gate"+number) or kinds.has("lever"+number) or kinds.has("plate"+number)
		if light.visible:
			var enabled: bool = rules.powered(i+1)
			light.text = number+(" 已接通" if enabled else " 未接通")
			if rules.wired(i+1) or rules.has_radio():
				var net := Wiring.diagnose(objects,i+1,rules)
				if net.gates > 0:
					light.text = "%s 号门 %d/%d" % [number,net.on,net.gates]
					enabled = net.on > 0
					light.tooltip_text = "通电门数 / 总门数    " + net.summary
				elif net.receivers > 0 or (rules.has_radio() and net.sources>0):
					light.text = "%s 号输入 %d/%d" % [number,net.high,net.sources]
					enabled = net.high > 0
					light.tooltip_text = "已开启的信号源 / 信号源总数    " + net.summary
				else:
					light.tooltip_text = net.summary
			else:
				light.tooltip_text = "同号联动"
			light.add_theme_color_override("font_color", (GOLD if i==0 else Color("#71e1fb")) if enabled else Color("#b3c0b9"))
	play_stats = "%d 步" % rules.steps
	if not indicators.is_empty():
		play_stats = "    ".join(indicators)+"    "+play_stats
	if not rules.bridges.is_empty():
		play_stats = "浮桥 %d 格    " % rules.bridges.size() + play_stats


func describe(_key: String, cell: Vector2i, editing: bool, grid: bool, _wall: bool, _occupied: bool) -> void:
	grid_button.text = "关网格 G" if grid else "开网格 G"
	detail.text = ("%s    %d 行 %d 列" % ["粘贴" if tool == "paste" else tool_name(brush),cell.y+1,cell.x+1]) if editing else play_stats
	if editing and tool == "wire":
		detail.text = "%d 号线    %d 行 %d 列" % [wire_channel,cell.y+1,cell.x+1]
	if notice > 0:
		notice -= get_process_delta_time()
		return
	var label := play_hint
	if editing:
		if tool == "wire":
			label = "左拖接线    右拖擦线    Shift 折线    1 / 2 换色"
		elif tool == "select":
			label = "左键框选所有图层，松开复制    右键取消"
		elif tool == "paste":
			label = "左键粘贴    " + stamp_hint + "    点模式切换    右键结束"
		elif tool == "fill":
			label = "左键替换上下左右相连的同种地形    右键取样"
		elif tool == "rect":
			label = "拖动填充矩形    右键擦墙或取样    Tab 换层"
		elif brush == "D":
			label = "冰豌豆结冰 3 秒    推箱入水搭桥"
		elif brush in ["bush","dry_bush"]:
			label = "阻挡行走和推箱    火豌豆可点燃"
		elif object_mode:
			label = "左键放置    右键移除    Tab 换层    Ctrl+S 保存"
		else:
			label = "左键铺设    右键取样或拆墙    Tab 换层    B 砌墙"
	if editing and tool=="brush" and part_mode:
		label = "X 换方向    左键放置    右键移除    C 接线"
	if editing and tool=="brush" and radio_mode:
		label = "选档后点击放置    Shift+左键取样"
	if not inspection.is_empty():
		label = inspection
	if hint.text != label:
		hint.text = label
		hint.tooltip_text = label
