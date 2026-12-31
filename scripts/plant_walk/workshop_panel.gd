extends ColorRect
## 工坊弹窗只编辑候选数据。取消、粘贴无效分享码或保存失败都不更换当前地图。
const Blueprints := preload("res://scripts/plant_walk/workshop_blueprints.gd")
const Thumbnail := preload("res://scripts/plant_walk/workshop_thumbnail.gd")
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const UI := preload("res://scripts/plant_walk/workshop_toolbar.gd")
const LIGHT := Color("#f1f3db")
var ui: UI
var box: VBoxContainer
var message: Label
var field: LineEdit
var clue: LineEdit
var cols: SpinBox
var rows: SpinBox
var panel: PanelContainer
var page := ""
var default_slot := 1
var slot_group: Array[Button] = []
var confirmed := -1
var alignment_point := Vector2i.ONE
var crop_request := Rect2i()
var alignment_buttons: Array[Button] = []


func _ready() -> void:
	ui = get_parent()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#061712bc")
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel = PanelContainer.new()
	center.add_child(panel)
	panel.custom_minimum_size.x = 710
	var bg := ui._style(Color("#142f27"),Color("#84996c"),24)
	bg.content_margin_bottom = 17
	bg.content_margin_top = 17
	bg.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel",bg)
	var theme_data := Theme.new()
	theme_data.default_font = ui.font
	theme_data.default_font_size = 16
	panel.theme = theme_data
	box = VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation",11)
	hide()


func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	box.add_child(row)
	return row


func _text(label: String, tint := LIGHT) -> Label:
	var item := ui._label(box,label,16,tint)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return item


func _link(row: Control, caption: String, action: String) -> Button:
	var btn := ui._action(row,caption,action)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size.y = 36
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.tooltip_text = caption
	return btn


func _heading(caption: String) -> void:
	var head := _row()
	var label := ui._label(head,caption,22,UI.GOLD)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui._action(head,"关闭  Esc","close")


func _line(row: HBoxContainer, label: String, content: String, limit: int) -> LineEdit:
	ui._label(row,label,16,LIGHT)
	var entry := LineEdit.new()
	entry.max_length = limit
	entry.text = content
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.custom_minimum_size.y = 38
	row.add_child(entry)
	return entry


func _number(row: HBoxContainer,label: String, low: int, high: int, value: int) -> SpinBox:
	ui._label(row,label,16,LIGHT)
	var number := SpinBox.new()
	number.min_value = low
	number.max_value = high
	number.value = value
	number.custom_minimum_size = Vector2(124,38)
	row.add_child(number)
	return number


func _slots(store: Store, saving: bool) -> void:
	slot_group.clear()
	var line: HBoxContainer
	for i in range(1,7):
		if i % 2 == 1:
			line = _row()
		var exists := store.has_slot(i)
		var data := store.load_slot(i) if exists else {}
		var info := "空存档"
		if not data.is_empty():
			info = "%s    %d × %d" % [data.name,data.rows[0].length(),data.rows.size()]
		elif exists:
			info = "文件损坏"
		var caption := "%02d    %s" % [i,info]
		var b := _link(line,caption,("slot" if saving else "open")+str(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not saving and data.is_empty()
		slot_group.append(b)


func select_slot(i: int) -> void:
	confirmed = -1
	default_slot = i
	for index in slot_group.size():
		slot_group[index].add_theme_stylebox_override("normal",ui._style(
			Color("#775022") if index+1==i else Color("#2e483e"),
			UI.GOLD if index+1==i else Color("#577660"),12))
	message.text = "选中存档 %02d。已有作品需要再次确认才会覆盖。" % i


func _align_at(index: int) -> void:
	alignment_point = Vector2i(index % 3, index / 3)
	for i in alignment_buttons.size():
		alignment_buttons[i].add_theme_stylebox_override("normal",ui._style(
			Color("#775022") if index == i else Color("#2e483e"),
			UI.GOLD if index == i else Color("#577660"),12))
	crop_request = Rect2i()
	message.text = "新增区域铺草坪。缩小时将先提示裁剪范围，调整后可撤销。"


func _plan_card(parent: Control, title: String, action: String, plan: Dictionary) -> Button:
	var card := _link(parent,"",action)
	card.custom_minimum_size = Vector2(0,78)
	card.tooltip_text = title
	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,9)
	if not plan.is_empty():
		content.add_child(Thumbnail.new(plan))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(words)
	var caption := ui._label(words,title,16,LIGHT)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if plan.is_empty():
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var dimensions := ui._label(words,"%d 列 × %d 行" % [plan.size.x,plan.size.y],14,UI.GOLD)
		dimensions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func show_plans(shelf: Blueprints, examples: Array, source: Dictionary, saving: bool) -> void:
	_begin("file_plan" if saving else "plans")
	if saving:
		_heading("存为图纸    /    %d 列 × %d 行" % [source.size.x,source.size.y])
		var name_row := _row()
		name_row.add_child(Thumbnail.new(source))
		field = _line(name_row,"图纸名",source.get("name","我的建筑"),Blueprints.MAX_NAME_LENGTH)
		field.select_all()
		field.grab_focus()
		_text("选择一个位置保存。图纸包含地形、墙、机关和导线。出生点留在原图。",UI.GOLD)
	else:
		_heading("花园工坊    /    图纸库")
		_text("搭建样板",UI.GOLD)
		var samples := _row()
		for i in examples.size():
			_plan_card(samples,examples[i].name,"sample_plan"+str(i),examples[i])
		_text("我的图纸",UI.GOLD)
	var row: HBoxContainer
	for slot in range(1,Blueprints.SLOT_COUNT+1):
		if slot % 2 == 1:
			row = _row()
		var plan := shelf.load_slot(slot)
		var label: String = plan.get("name","文件损坏" if shelf.has_slot(slot) else "空图纸")
		var command := ("write_plan" if saving else "use_plan")+str(slot)
		var btn := _plan_card(row,"%02d   %s" % [slot,label],command,plan)
		btn.disabled = plan.is_empty() and not saving
	if saving:
		message = _text("点击空位即可保存，覆盖已有图纸时需要再次确认。")
	else:
		message = _text("选择一张图纸预览，左键放置。也可以在地图上框选建筑，保存为自己的图纸。")
		var actions := _row()
		_link(actions,"框选新建筑","new_selection")
		_link(actions,"继续上次粘贴   Ctrl+V","paste").disabled = source.is_empty()
		_link(actions,"存下上次选区","file_plan").disabled = source.is_empty()


func _begin(kind: String) -> void:
	for item in box.get_children():
		box.remove_child(item)
		item.queue_free()
	page = kind
	confirmed = -1
	show()


func show_page(kind: String, data: Dictionary, store: Store, examples: Array, count: int, has_next: bool) -> void:
	_begin(kind)
	match page:
		"library":
			_heading("花园工坊   /   地图册")
			_text("任选一张试玩，按 E 改造。第 12 关可体验冰豌豆过河和火豌豆烧灌木。",UI.GOLD)
			var demos := _row()
			for i in examples.size():
				if i > 0 and i % 3 == 0:
					demos = _row()
				var demo := _link(demos,"%02d    %s" % [i+1,examples[i].name],"demo"+str(i))
				demo.tooltip_text = examples[i].hint
				if i == 11:
					demo.add_theme_color_override("font_color",Color("#ffecbb"))
					demo.add_theme_stylebox_override("normal",ui._style(Color("#794329"),Color("#ffbb61"),12))
				elif i >= 9:
					demo.add_theme_color_override("font_color",Color("#98f3ff"))
					demo.add_theme_stylebox_override("normal",ui._style(Color("#164451"),Color("#65acc1"),12))
				elif i >= 6:
					demo.add_theme_color_override("font_color",UI.GOLD)
					demo.add_theme_stylebox_override("normal",ui._style(Color("#3e4830"),Color("#9d9756"),12))
			_text("本地作品",UI.GOLD)
			_slots(store,false)
			var footer := _row()
			_link(footer,"新建地图","new")
			_link(footer,"地形样板","template")
			_link(footer,"打开自动草稿","open0").disabled = not store.has_slot(0)
			_link(footer,"导入分享码","import")
			_link(footer,"分享当前地图","share")
			message = _text("编辑后自动保存到一个临时草稿。想保留不同版本，请使用手动存档。")
		"save":
			_heading("保存作品")
			field = _line(_row(),"地图名称",data.name,20)
			clue = _line(_row(),"玩法提示",data.get("hint",""),160)
			_slots(store,true)
			message = _text("",UI.GOLD)
			select_slot(default_slot)
			var footer := _row()
			_link(footer,"另存到选中位置","write")
		"new":
			_heading("新建地图")
			field = _line(_row(),"地图名称","我的花园",20)
			var dimensions := _row()
			cols = _number(dimensions,"列数",Store.MIN_SIZE.x,Store.MAX_SIZE.x,13)
			rows = _number(dimensions,"行数",Store.MIN_SIZE.y,Store.MAX_SIZE.y,9)
			message = _text("从空白草坪开始。可以创建 7 至 40 列、5 至 24 行的地图。")
			_link(_row(),"开始搭建","create")
		"resize":
			_heading("调整地图    /    当前 %d 列 × %d 行" % [data.rows[0].length(),data.rows.size()])
			var dimensions := _row()
			cols = _number(dimensions,"列数",Store.MIN_SIZE.x,Store.MAX_SIZE.x,data.rows[0].length())
			rows = _number(dimensions,"行数",Store.MIN_SIZE.y,Store.MAX_SIZE.y,data.rows.size())
			_text("选择固定位置，例如固定左上角时，只改变右边和下边。",UI.GOLD)
			alignment_buttons.clear()
			var line: HBoxContainer
			for caption in ["左上","上方","右上","左侧","居中","右侧","左下","下方","右下"]:
				var index := alignment_buttons.size()
				if index % 3 == 0:
					line = _row()
				var button := ui._button(line,caption,_align_at.bind(index))
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				button.custom_minimum_size.y = 34
				alignment_buttons.append(button)
			message = _text("")
			_align_at(4)
			_link(_row(),"应用尺寸","apply_size")
		"share","import":
			var exporting := page=="share"
			_heading("分享当前地图" if exporting else "导入地图")
			field = _line(_row(),"分享码",store.encode(data) if exporting else "",Store.MAX_CODE_LENGTH)
			field.editable = not exporting
			field.placeholder_text = "粘贴 GARDEN1 至 GARDEN5 分享码"
			message = _text("只分享初始地图和提示。带灌木的地图需要支持 GARDEN5 的工坊。" if exporting else "导入后可试玩或编辑。需要长期保留时请另存到本地。")
			_link(_row(),"复制分享码" if exporting else "读取地图","copycode" if exporting else "readcode")
			field.grab_focus()
		"switch":
			_heading("保留当前作品？")
			_text("当前地图只在自动草稿中。切换后，下一次编辑将替换这份草稿。")
			var line := _row()
			_link(line,"先去保存","save")
			_link(line,"继续切换","accept")
		"won":
			_heading("到达终点！")
			_text("%s    共走了 %d 步" % [data.name,count],UI.GOLD)
			var line := _row()
			if has_next:
				_link(line,"下一关","next")
			_link(line,"再玩一次","retry")
			_link(line,"改造这张地图","edit")
			_link(line,"地图册","library")
		"radio_help":
			_heading("花园工坊    /    无线电")
			_text("把压板的信号送到远处的门",UI.GOLD)
			var samples := _row()
			samples.alignment = BoxContainer.ALIGNMENT_CENTER
			for item: Array in [["plate1","压板"],["tx_06","产生器 · 6 档"],["rx_06","接收器 · 6 档"],["gate2","闸门"]]:
				if item[0]=="rx_06":
					ui._label(samples,"  ·  ·  ·    ",18,UI.GOLD)
				var icon := TextureRect.new()
				icon.texture = UI.Props.icon(item[0])
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.custom_minimum_size = Vector2(47,47)
				samples.add_child(icon)
				ui._label(samples,item[1],15,LIGHT)
			_text("按 E 编辑，先放压板和闸门。按 T 选信号产生器，放在压板上、下、左、右紧邻的一格。再选信号接收器，贴着闸门放。对角和隔格都无效。")
			_text("档位相同就能隔空控制",UI.GOLD)
			_text("点选 1 至 16 档，再点击地图放置或替换。Shift+左键复制设备和档位，按 [ 或 ] 调档。悬停查看配对情况，红点提示接错或缺件。")
			_text("人或木箱压住踏板、打开开关，都能发信。同档任一产生器发信，所有同档接收器亮起，打开相邻的门。门和压板可以不同色。")
			_text("放入无线设备后，电线仍可用，同号自动联动停用。移除全部无线设备可恢复。",UI.GOLD)
			var footer := _row()
			_link(footer,"地图册","library")
			_link(footer,"回到地图","close")
		"logic_help":
			_heading("花园工坊    /    逻辑元件")
			_text("先试一扇延时门",UI.GOLD)
			_text("放一个 1 号开关和一扇 2 号门。按 L 选延时器，用 X 选「金入蓝出」再放到中间。按 C 从开关拉金线到元件，再从元件拉蓝线到门。两种线都要铺到元件脚下。")
			_text("信号与记忆",UI.GOLD)
			for part: String in UI.Wiring.PARTS:
				var line := _row()
				var icon := TextureRect.new()
				icon.texture = UI.Props.icon(part+"_g")
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.custom_minimum_size = Vector2(32,32)
				line.add_child(icon)
				var tag := ui._label(line,UI.Wiring.PARTS[part][0],16,UI.GOLD)
				tag.custom_minimum_size.x = 62
				ui._label(line,UI.Wiring.PARTS[part][1],15,LIGHT)
			_text("移动一步，电路结算一次。Ctrl+Z 同时撤回移动与元件状态。悬停查看输入和输出，红圈表示接线有误。输出不能绕回自身。")
			var footer := _row()
			_link(footer,"接线说明","wiring_help")
			_link(footer,"明白了","close")
		"wiring_help":
			_heading("花园工坊    /    接线说明")
			_text("先接通一扇门",UI.GOLD)
			_text("在机关栏放一个 1 号开关和一扇 1 号闸门。按 C 进入布线，选金线，从开关脚下拖到门脚下。按 E 试玩，踩下开关看金线点亮。")
			_text("1 号金线    ·    2 号蓝线",UI.GOLD)
			_text("按 1 或 2 换色。左键拖动铺线，右键只擦当前颜色，按住 Shift 拖动可预览直角路线。线能穿过墙和深水，两种颜色可以绝缘交叉。")
			_text("同色线路按上下左右连接。普通门需要同一段线上的信号源全亮。逻辑元件读取各个信号，按自己的规则输出。红圈标出接线问题。")
			_text("旧关卡和自动接线",UI.GOLD)
			_text("每个编号单独判断。没有无线设备且该色未布线时，同号机关联动。铺下第一格线后，此编号只沿导线工作。")
			_text("一键接线会连接本色全部端点。想保留多个独立分支，请手动接线。Ctrl+Z 可撤回整次操作。")
			var footer := _row()
			_link(footer,"逻辑元件","logic_help")
			_link(footer,"明白了","close")
		"help":
			_heading("花园工坊   /   玩法说明")
			_text("试玩",UI.GOLD)
			_text("WASD 移动，鼠标转向。按住右键瞄准，左键连发。樱桃右键引爆。Q 编队，1～4 切人。")
			_text("搭桥",UI.GOLD)
			_text("推箱入深水可以搭桥。冰豌豆移动或登场时，脚下和上下左右的水面结冰 3 秒，重复经过刷新计时。火豌豆击中灌木可以烧出通路。")
			_text("机关",UI.GOLD)
			_text("人和箱子都能压住踏板。踩开关切换通断。编辑时按 C 布线，L 选逻辑元件，T 选无线收发设备。有无线设备时，全图同号联动停用。")
			_text("搭建",UI.GOLD)
			_text("E 切换编辑与试玩。Tab 换工具栏，B 砌墙。左键放置，右键移除机关或墙。矩形整片铺地，填充替换相连地形，框选复制各层。Ctrl+Z 撤回，Ctrl+Y 重做。滚轮缩放，中键拖图。")
			_text("框选后用 Q / R 左右转，H / V 镜像。左键放置，右键结束，Ctrl+V 继续粘贴。可存为图纸跨地图使用。")
			_text("Ctrl+S 保存。试玩时 Ctrl+Z 撤回，R 重试，F 全景，Ctrl+0 恢复跟随。")
			var footer := _row()
			_link(footer,"接线说明","wiring_help")
			_link(footer,"逻辑元件","logic_help")
			_link(footer,"无线电","radio_help")
		"error":
			_heading("暂时无法保存草稿")
			message = _text(store.error,UI.GOLD)
			_link(_row(),"手动保存","save")
			_link(_row(),"直接退出，放弃未存修改","discard")
