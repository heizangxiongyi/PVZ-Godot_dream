extends Control
## 属性面板。播放时只同步读数，手动输入中的字段保留焦点和光标。
const Film := preload("res://scripts/theater/project.gd")
const UI := preload("res://scripts/theater/ui.gd")
const TITLES := {"actor":"演员","effect":"特效","camera":"摄影机","prop":"道具","background":"背景","subtitle":"字幕","audio":"声音"}
const ACTIONS := {"idle":"待机","attack":"攻击"}
const PERCENT := ["sx","sy","scale","alpha","volume"]
signal changed(field:String,value:Variant)
signal command(code:String)
signal animation_toggled(channel:String)
signal whole_toggled()

const CHANNEL_FIELDS := Film.PARTS
var _channels := {}

var _form:Control
var _id := -1
var _kind := ""
var _locked := false
var _linked := true
var _edits := {}
var _spins := {}
var _choices := {}
var _buttons := {}
var _previous := {}
var _default_camera:Dictionary = Film.blank().layers[0]


func _ready() -> void:
	UI.box(self,0,0,238,350,UI.PANEL)


func _input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var edit := get_viewport().gui_get_focus_owner() as LineEdit
		if edit and is_ancestor_of(edit) and not edit.get_global_rect().has_point(edit.get_global_mouse_position()):
			edit.release_focus()


func _text(field:String,x:int,y:int,w:int,title:String) -> void:
	var edit := LineEdit.new()
	edit.placeholder_text = title
	edit.tooltip_text = title
	edit.editable = not _locked
	UI.input_style(edit)
	UI.place(_form,edit,x,y,w,27)
	_edits[field] = edit
	edit.text_submitted.connect(func(_value):edit.release_focus())
	edit.focus_exited.connect(func():
		if edit == _edits.get(field) and edit.text != _previous.get(field,""):
			_previous[field] = edit.text
			changed.emit(field,edit.text))


func _number(field:String,title:String,x:int,y:int,left:int,width:int,lo:float,hi:float,step:=1.0) -> void:
	if left>0:UI.label(_form,title,x,y,left,27,13,UI.DIM)
	var spin := UI.number(_form,x+left,y,width-left,lo,hi,step,lo,_number_changed.bind(field))
	spin.editable = not _locked
	spin.get_line_edit().add_theme_font_size_override("font_size",13)
	_spins[field] = spin


func _number_changed(value:float,field:String) -> void:
	if _locked:return
	if field in PERCENT:value /= 100.0
	if field in ["sx","sy"] and _linked:field = "scale"
	changed.emit(field,value)


func _action_menu(y:int) -> void:
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.focus_mode = Control.FOCUS_NONE
	pick.add_theme_font_size_override("font_size",13)
	pick.disabled = _locked
	UI.paint(pick,0)
	for code in ACTIONS:
		pick.add_item(ACTIONS[code])
	UI.place(_form,pick,116,y,112,27)
	_choices.action = pick
	pick.item_selected.connect(func(index):changed.emit("action",ACTIONS.keys()[index]))


func _toggle(field:String,title:String,x:int,y:int,w:int,h:int,tip:String) -> void:
	var b := UI.button(_form,title,x,y,w,h,func():
		if field=="link":
			_linked = not _linked
			_mark("link",_linked,"=","≠")
		else:
			changed.emit(field,not _previous[field]),0,tip,13)
	b.disabled = _locked and field!="locked"
	_buttons[field] = b


func _mark(field:String,active:bool,yes:String,no:String) -> void:
	if _previous.get(field)==active:return
	_previous[field] = active
	var b:Button = _buttons[field]
	b.text = yes if active else no
	UI.paint(b,2 if active else 0)


func _cmd(code:String,title:String,x:int,y:int,w:int,mode:=0) -> void:
	var b := UI.button(_form,title,x,y,w,28,command.emit.bind(code),mode,"",13)
	b.disabled = _locked
	_buttons[code] = b


func _build(item:Dictionary) -> void:
	_channels.clear()
	_edits.clear()
	_choices.clear()
	_spins.clear()
	_buttons.clear()
	_previous.clear()
	if _form:
		_form.hide()
		_form.queue_free()
	_id = item.id
	_kind = item.kind
	_locked = item.locked
	_form = Control.new()
	UI.place(self,_form,0,0,238,350)
	UI.label(_form,"效果控件",10,7,72,25,15,UI.TEXT)
	UI.label(_form,TITLES[_kind],79,7,44,25,12,UI.DIM)
	if _kind!="camera":
		_toggle("visible","显示",126,7,48,24,"切换图层可见性或静音")
		_toggle("locked","锁定",179,7,49,24,"锁定或解锁图层")
	_text("name",10,37,218,"图层名称")
	if _kind in ["audio","subtitle"]:
		_clip_fields()
	else:
		_pose_fields(item)
	UI.box(_form,10,297,218,1,UI.LINE)
	if _kind=="camera":
		if UI.mobile():
			UI.button(_form,"−  拉远",10,303,105,36,_zoom.bind(1.0/1.15))
			UI.button(_form,"＋  推近",122,303,106,36,_zoom.bind(1.15))
		else:
			UI.label(_form,"拖动舞台平移镜头 · 滚轮变焦",10,306,218,29,13,UI.DIM,true)
	elif _kind=="background":
		_cmd("remove","删除背景",10,306,218,4)
	else:
		_cmd("up","上移",10,306,51)
		_cmd("down","下移",66,306,51)
		_cmd("copy","复制",122,306,50)
		_cmd("remove","删除",177,306,51,4)


func _zoom(factor:float) -> void:
	var spin:SpinBox = _spins.scale
	spin.value = maxf(spin.value+1,spin.value*factor) if factor>1 else minf(spin.value-1,spin.value*factor)


func _pose_fields(item:Dictionary) -> void:
	_buttons.whole = UI.button(_form,"整体调整",10,69,104,27,whole_toggled.emit,0,
		"开启时对位置、旋转、缩放和不透明度做整段调整。\n关闭后，已开启动画的属性在当前时刻编辑。",13)
	_buttons.details = UI.button(_form,"关键帧  ›",120,69,108,27,command.emit.bind("details"),2,"展开或收起各属性的关键帧时间线",13)
	var y := 103
	for channel in Film.channels(item):
		var stop_watch := UI.button(_form,"",10,y,24,27,animation_toggled.emit.bind(channel),0)
		stop_watch.disabled = _locked
		stop_watch.draw.connect(_draw_watch.bind(stop_watch))
		_channels[channel] = stop_watch
		match channel:
			"position":
				UI.label(_form,"位置",39,y,31,27,13,UI.DIM)
				_number("x","X",72,y,13,76,-9999,9999)
				_number("y","Y",152,y,13,76,-9999,9999)
			"rotation":
				_number("r","旋转 °",39,y,77,189,-3600,3600)
			"scale":
				if _kind=="camera":
					_number("scale","变焦 %",39,y,77,189,2,3000)
				else:
					UI.label(_form,"缩放%",39,y,36,27,12,UI.DIM)
					_number("sx","",77,y,0,62,2,3000)
					_toggle("link","=",142,y,21,27,"宽高联动。点击切换等比或独立缩放")
					_number("sy","",166,y,0,62,2,3000)
					_spins.sx.tooltip_text = "宽度（百分比）"
					_spins.sy.tooltip_text = "高度（百分比）"
			"alpha":
				_number("alpha","不透明度 %",39,y,77,189,0,100)
			"flip":
				UI.label(_form,"水平翻转",39,y,72,27,13,UI.DIM)
				_toggle("flip","原方向",116,y,112,27,"左右镜像")
			"action":
				UI.label(_form,"动作",39,y,72,27,13,UI.DIM)
				_action_menu(y)
		y += 32
	if _kind=="camera":
		UI.label(_form,"点击属性旁的秒表，开启动画",10,216,218,23,13,UI.DIM,true)
		UI.label(_form,"再次点击可关闭该项动画",10,242,218,23,13,UI.DIM,true)


func _draw_watch(button:Button) -> void:
	var active:bool = button.get_meta("animated",false)
	var ink := UI.GREEN if active else UI.DIM
	if button.disabled:ink = UI.LINE
	var center := Vector2(12,15)
	if active:button.draw_circle(center,6.5,Color(ink,0.19))
	button.draw_arc(center,6.4,0,TAU,32,ink,1.5,true)
	button.draw_line(Vector2(9.5,5.5),Vector2(14.5,5.5),ink,1.7,true)
	button.draw_line(Vector2(12,5.5),Vector2(12,8.5),ink,1.5,true)
	button.draw_line(Vector2(16,10),Vector2(18,8),ink,1.5,true)
	button.draw_line(center,center+Vector2(0,-4),ink,1.4,true)
	button.draw_line(center,center+Vector2(3,1.5),ink,1.4,true)


func _sync_channels(item:Dictionary,t:float,whole:bool) -> Dictionary:
	# 强制整体时保留菱形实心状态，表示关键帧仍在，只是当前编辑基础值。
	if _previous.get("whole")!=whole:
		_previous.whole = whole
		_buttons.whole.text = "✓ 整体调整" if whole else "整体调整"
		UI.paint(_buttons.whole,2 if whole else 0)
		_buttons.details.text = "关键帧  ›" if whole else "◆  关键帧"
		UI.paint(_buttons.details,0 if whole else 5)
	var values:Dictionary = item.base.duplicate()
	var sample:Dictionary = Film.sample(item,t)
	for channel:String in _channels:
		var active:bool = not item.tracks.get(channel,[]).is_empty()
		if active and (not whole or channel in ["action","flip"]):
			for field in CHANNEL_FIELDS[channel]:
				values[field] = sample[field]
		var b:Button = _channels[channel]
		if b.get_meta("animated",false)==active and not b.tooltip_text.is_empty():continue
		b.set_meta("animated",active)
		b.queue_redraw()
		UI.paint(b,2 if active else 0)
		var title:String = Film.CHANNELS[channel]
		if active:
			b.tooltip_text = "关闭「%s」动画。确认后清除该项关键帧，保留当前画面。"%title
		else:
			b.tooltip_text = "开启「%s」动画，在当前时间插入关键帧。\n若不在开头，另在 0 秒保留初始值。"%title
	return values


func _clip_fields() -> void:
	_number("start","开始（秒）",10,76,92,218,0,300,0.01)
	_number("length","时长（秒）",10,112,92,218,0.01,36000,0.01)
	if _kind=="subtitle":
		UI.label(_form,"字幕内容",10,148,218,21,13,UI.DIM)
		_text("text",10,172,218,"输入字幕，回车保存")
		_number("font","字号",10,211,92,218,10,160)
		_number("y","纵向位置 Y",10,247,92,218,0,720)
	else:
		_number("offset","截取起点（秒）",10,148,99,218,0,36000,0.01)
		_number("volume","音量 %",10,184,99,218,0,200)
		UI.label(_form,"截取起点从原音频开头计算",10,227,218,28,13,UI.DIM)


func refresh(item:Dictionary,t:float,whole:bool=true) -> void:
	if item.is_empty():item = _default_camera
	if _id!=item.id or _kind!=item.kind or _locked!=item.locked:
		_build(item)
	var animated := _kind not in ["audio","subtitle"]
	var values := _sync_channels(item,t,whole) if animated else item
	for key:String in _edits:
		var edit:LineEdit = _edits[key]
		if not edit.has_focus() and edit.text!=item[key]:
			edit.text = item[key]
		_previous[key] = item[key]
	for key:String in _spins:
		var spin:SpinBox = _spins[key]
		if not spin.get_line_edit().has_focus():
			var v:float = values["sx" if key=="scale" else key]
			spin.set_value_no_signal(v * (100.0 if key in PERCENT else 1.0))
	if _choices.has("action"):
		_choices.action.select(ACTIONS.keys().find(values.action))
	if _kind!="camera":
		_mark("visible",item.visible,"显示" if _kind!="audio" else "有声","隐藏" if _kind!="audio" else "静音")
		_mark("locked",item.locked,"解锁","锁定")
	if _buttons.has("link"):
		_mark("link",_linked,"=","≠")
	if _buttons.has("flip"):
		_mark("flip",values.flip,"已翻转","原方向")
