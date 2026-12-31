extends Control
## 植物剧场。工程为可序列化的纯数据，演员、音频和视口由舞台按需重建。
const Film := preload("res://scripts/theater/project.gd")
const Archive := preload("res://scripts/theater/archive.gd")
const Actor := preload("res://scripts/theater/actor.gd")
const UI := preload("res://scripts/theater/ui.gd")
const MENU := "res://scenes/main/03MiniGameChooesLevel.tscn"
const Presets := preload("res://scripts/theater/presets.gd")
const LIMIT := 200
const MobileFiles := preload("res://scripts/theater/mobile_files.gd")
var mobile := UI.mobile()

var doc := Film.demo()
var archive := Archive.new()
var path := ""
var selected := 2
var time := 0.0
var playing := false
var rendering := false
var previous_auto_quit := true
var history := []
var future := []
var revision := 0
var saved_revision := 0
var serial := 0
var view := SubViewport.new()
var stage := preload("res://scripts/theater/stage.gd").new()
var monitor := TextureRect.new()
var key_panel := preload("res://scripts/theater/key_panel.gd").new()
var details_title:Label
var details_tip:Label
var clear_dialog := ConfirmationDialog.new()
var clear_channel := ""
var canvas := preload("res://scripts/theater/canvas.gd").new()
var timeline := preload("res://scripts/theater/timeline.gd").new()
var inspector := preload("res://scripts/theater/inspector.gd").new()
var library := preload("res://scripts/theater/library.gd").new()
var exporter := preload("res://scripts/theater/exporter.gd").new()
var undo_button:Button
var redo_button:Button
var save_button:Button
var play_button:Button
var camera_button:Button
var grid_button:Button
var clock:Label
var length_box:SpinBox
var big := TextureRect.new()
var notice:Label
var timer := Timer.new()
var cover:Panel
var progress := ProgressBar.new()
var status:Label
var chooser := FileDialog.new()
var picking := ""
var confirm := ConfirmationDialog.new()
var pending := ""
var info := AcceptDialog.new()


func _ready() -> void:
	SoundManager.stop_bgm()
	previous_auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(_close_requested)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC"])
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 14
	view.size = Vector2i(1280,720)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	view.add_child(stage)
	add_child(exporter)
	UI.box(self,0,0,1066,600,UI.DARK)
	_header()
	UI.place(self,library,0,46,192,350)
	library.request.connect(_add)
	monitor.texture = view.get_texture()
	monitor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UI.place(self,monitor,204,50,608,342)
	canvas.stage = stage
	UI.place(self,canvas,204,50,608,342)
	canvas.picked.connect(_select)
	canvas.pause.connect(_pause)
	canvas.begin_move.connect(_remember)
	canvas.moved.connect(_pose)
	canvas.tile.connect(_paint)
	UI.place(self,inspector,828,46,238,350)
	inspector.changed.connect(_edit)
	inspector.command.connect(_command)
	inspector.animation_toggled.connect(_animation_toggle)
	inspector.whole_toggled.connect(_details.bind(false))
	UI.place(self,key_panel,746,46,320,350)
	key_panel.hide()
	key_panel.key_moved.connect(_move_key)
	key_panel.key_removed.connect(_cut)
	key_panel.toggle_key.connect(_toggle_key)
	key_panel.seek_requested.connect(_seek)
	key_panel.curve_changed.connect(_curve)
	key_panel.closed.connect(_details.bind(false))
	details_title = UI.label(self,"",14,49,480,31,14,UI.GREEN)
	details_tip = UI.label(self,"",14,357,480,37,13,UI.DIM,true)
	details_title.hide()
	details_tip.hide()
	add_child(clear_dialog)
	clear_dialog.title = "关闭属性动画"
	clear_dialog.ok_button_text = "关闭并保留当前值"
	clear_dialog.cancel_button_text = "取消"
	clear_dialog.confirmed.connect(_disable_channel)
	_transport()
	UI.place(self,timeline,0,438,1066,162)
	timeline.selected.connect(_select)
	timeline.seek_requested.connect(_seek)
	timeline.clip_moved.connect(_move_clip)
	_overlays()
	_refresh(true)
	get_window().files_dropped.connect(_drop)


func _exit_tree() -> void:
	get_tree().auto_accept_quit = previous_auto_quit


func _close_requested() -> void:
	if rendering:
		exporter.cancel()
		return
	if clear_dialog.visible or confirm.visible or info.visible or not picking.is_empty():return
	var focus := get_viewport().gui_get_focus_owner()
	if focus:focus.release_focus()
	_request("quit")


func _header() -> void:
	UI.box(self,0,0,1066,44,UI.PANEL)
	UI.place(self,preload("res://scripts/theater/icon.gd").new(),12,5,34,34)
	UI.label(self,"植物剧场",53,3,100,38,19,UI.TEXT)
	UI.button(self,"新建",158,7,52,30,_request.bind("new"),3,"Ctrl + N")
	UI.button(self,"打开",212,7,52,30,_request.bind("open"),3,"Ctrl + O")
	save_button = UI.button(self,"保存",266,7,58,30,_save,2,"Ctrl + S")
	UI.button(self,"另存",327,7,52,30,_choose.bind("save"),3,"Ctrl + Shift + S")
	UI.box(self,389,11,1,22,UI.LINE)
	undo_button = UI.button(self,"撤销",402,7,53,30,_undo,3,"Ctrl + Z")
	redo_button = UI.button(self,"重做",457,7,53,30,_redo,3,"Ctrl + Shift + Z")
	UI.button(self,"样片",526,7,55,30,_request.bind("demo"),3,"载入《夜里的阳光》")
	UI.button(self,"帮助",583,7,55,30,_help,3,"使用说明与快捷键   F1")
	var menu := MenuButton.new()
	menu.text = "表演预设 ▾"
	menu.focus_mode = Control.FOCUS_NONE
	menu.tooltip_text = "选演员或道具，一键加入动作或推近镜头"
	UI.paint(menu,2)
	UI.place(self,menu,649,7,99,30)
	var popup := menu.get_popup()
	for i in Presets.NAMES.size():
		if i==6:popup.add_separator()
		popup.add_item(Presets.NAMES[i],i)
	menu.about_to_popup.connect(_pause)
	popup.id_pressed.connect(_preset)
	UI.button(self,"▶  预演",756,7,84,30,_preview,2,"从头播放，按 Esc 或点击画面返回")
	if mobile:
		UI.button(self,"电脑端导出",848,7,104,30,_export_hint,0)
	else:
		UI.button(self,"导出视频",848,7,104,30,_choose.bind("export"),1,"MP4  /  720p  /  24 fps")
	UI.button(self,"返回",973,7,80,30,_request.bind("exit"),0,"返回小游戏")


func _transport() -> void:
	UI.box(self,0,396,1066,41,UI.PANEL)
	UI.button(self,"回首帧",10,402,65,29,_seek.bind(0.0),3,"Home")
	UI.button(self,"‹",79,402,28,29,_step.bind(-1),0,"上一帧  ←",19)
	play_button = UI.button(self,"播放",111,402,61,29,_toggle,1,"空格键")
	UI.button(self,"›",176,402,28,29,_step.bind(1),0,"下一帧  →",19)
	clock = UI.label(self,"",212,402,106,29,16,UI.GREEN,true)
	clock.tooltip_text = "分 : 秒 : 帧    每秒 24 帧"
	UI.label(self,"时长 / 秒",327,402,70,29,13,UI.DIM)
	length_box = UI.number(self,394,403,86,1,300,0.01,doc.duration,_duration)
	camera_button = UI.button(self,"摄影机",510,402,74,29,_select.bind(1),0,"拖动画面平移，滚轮推拉，双击选回演员")
	UI.button(self,"＋ 字幕",590,402,77,29,_add.bind("subtitle",""),0,"从播放头处插入字幕")
	UI.button(self,"＋ 配音",673,402,77,29,_choose.bind("audio"),0,"导入本地音频")
	grid_button = UI.button(self,"网格",759,402,61,29,_grid,3,"网格仅用于编辑，不会出现在视频中")
	UI.label(self,"时间轴缩放",858,402,96,29,13,UI.DIM,true)
	UI.button(self,"−",962,402,39,29,timeline.zoom_by.bind(0.666667),0,"缩小时间轴",18)
	UI.button(self,"+",1007,402,39,29,timeline.zoom_by.bind(1.5),0,"放大时间轴",17)


func _overlays() -> void:
	notice = UI.label(self,"",250,352,516,31,14,UI.TEXT,true)
	notice.add_theme_stylebox_override("normal",UI.style(Color("#0b151bed"),5))
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice.hide()
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(notice.hide)
	big.texture = view.get_texture()
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.place(self,big,0,0,1066,600)
	big.hide()
	big.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:_pause()
	)
	cover = UI.box(self,0,0,1066,600,Color("#071016e6"))
	var popup := UI.box(cover,313,209,440,182,UI.PANEL,12)
	UI.label(popup,"导出视频   ·   1280 × 720   /   24 fps",22,16,396,30,17,UI.TEXT,true)
	status = UI.label(popup,"",15,55,410,28,14,UI.GREEN,true)
	UI.place(popup,progress,36,90,368,12)
	progress.show_percentage = false
	progress.add_theme_stylebox_override("fill",UI.style(UI.GREEN))
	progress.add_theme_stylebox_override("background",UI.style(UI.DARK))
	UI.button(popup,"取消导出",162,126,116,33,exporter.cancel)
	cover.hide()
	exporter.progress.connect(func(value,note):progress.value = value*100;status.text = note)
	add_child(confirm)
	confirm.title = "植物剧场"
	confirm.dialog_text = "当前工程尚未保存，继续会丢失这次修改。"
	confirm.ok_button_text = "放弃修改并继续"
	confirm.cancel_button_text = "返回编辑"
	confirm.confirmed.connect(func():_proceed(pending))
	add_child(info)
	info.title = "植物剧场"
	info.ok_button_text = "知道了"
	add_child(chooser)
	if mobile:
		MobileFiles.configure(chooser)
		chooser.custom_action.connect(func(action:StringName):
			if action == &"system":_system_picker())
	else:
		chooser.access = FileDialog.ACCESS_FILESYSTEM
		chooser.use_native_dialog = true
		chooser.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	chooser.file_selected.connect(_file)
	chooser.canceled.connect(func():picking = "")


func _toast(message:String) -> void:
	notice.text = message
	notice.show()
	timer.start(2.4)


func _message(title:String,message:String) -> void:
	info.title = title
	info.dialog_text = message
	info.popup_centered()


func _export_hint() -> void:
	_pause()
	_message("视频导出仅限电脑版","手机上可编辑、预演和保存工程。\n将 .pstage 工程传到电脑，用电脑版植物剧场打开后即可导出视频。")


func _help() -> void:
	_pause()
	if mobile:
		_message("植物剧场  ·  触屏操作","1   点素材加入舞台，拖动演员移位，拖四角缩放，拖圆点旋转。\n2   点「摄影机」拖动画面，使用右侧的变焦按钮，轻点演员退出运镜。\n3   选地块后在舞台涂抹，点「橡皮擦」擦除，点「完成」退出绘制。\n4   上下滑动左侧轨道名翻轨。拖时间尺定位，拖字幕或配音片段改起点。\n5   在效果控件点秒表开启动画，点空心菱形加帧，点实心菱形删帧。\n6   预演时点画面暂停。系统返回键可逐层退出。\n7   工程保存在应用内，清除数据或卸载会丢失。视频请在电脑上导出。"+("\n     可在「另存」点「系统文件」备份 .pstage 工程。" if MobileFiles.native_available() else ""))
		return
	_message("植物剧场  ·  拍一场戏","1   选背景，再点植物、僵尸或道具放进镜头。可导入自己的图片和声音。\n2   整体调整时，拖动演员会移动整段。拖角缩放，拖圆点旋转。\n3   在效果控件里点属性旁的秒表开启动画，再换时间调这一项。\n     点「关键帧」可看每项的时间线，拖菱形改时间，右键删帧。\n     选「整体调整」回到摆位。下方主时间轴只负责图层、片段与定位。\n4   选摄影机拖动画面、滚轮推拉，双击演员退出运镜。中键也能平移。\n5   在要开口的时间点添加字幕或配音，拖片段改时间。地块用右键擦除。\n6   保存 .pstage 会带上导入的文件。导出视频需要 FFmpeg，可退回 PNG 序列。\n\n空格 播放 / 暂停    ← → 逐帧    K 当前属性插帧    Delete 删帧或图层    Esc 返回\nCtrl + Z 撤销    Ctrl + Shift + Z 重做    Ctrl + S 保存    Ctrl + Shift + S 另存")


func _item(id:int = -1) -> Dictionary:
	if id<0:id = selected
	for item in doc.layers:
		if item.id==id:return item
	return {}


func _buttons() -> void:
	undo_button.disabled = history.is_empty()
	redo_button.disabled = future.is_empty()
	save_button.text = "保存 *" if saved_revision!=revision else "保存"
	save_button.tooltip_text = ("" if mobile else "Ctrl + S    ")+(path if path else "未命名工程")


func _refresh(rebuild:=false) -> void:
	if rebuild:stage.rebuild(doc,archive)
	if _item().is_empty():selected = 1
	length_box.set_value_no_signal(doc.duration)
	timeline.sync(doc.layers,doc.duration,selected,time)
	UI.paint(camera_button,2 if selected==1 else 0)
	_buttons()
	_show_frame()


func _show_frame() -> void:
	stage.seek(time)
	timeline.playhead(time)
	canvas.time = time
	canvas.item = _item()
	canvas.playing = playing
	canvas.queue_redraw()
	var f := roundi(time*Film.FPS)
	clock.text = "%02d:%02d:%02d" % [f/1440,(f/24)%60,f%24]
	if big.visible:return
	if key_panel.visible and not canvas.item.has("tracks"):_layout(false)
	inspector.refresh(canvas.item,time,not key_panel.visible)
	if key_panel.visible:
		key_panel.sync(canvas.item,time,doc.duration)
		details_title.text = "效果控件    /    "+canvas.item.name
		details_tip.text = "已开启动画的属性只改当前帧，未开启的属性调整整段。"


func _pause() -> void:
	if not playing and not big.visible:return
	big.hide()
	playing = false
	play_button.text = "播放"
	stage.mute()
	time = minf(doc.duration,Film.frame(time))
	_show_frame()


func _toggle() -> void:
	if playing:
		_pause()
		return
	if time>=doc.duration:time = 0
	canvas.cancel()
	notice.hide()
	playing = true
	play_button.text = "暂停"
	_show_frame()
	stage.sync_audio(time)


func _preview() -> void:
	_pause()
	time = 0
	big.show()
	_toggle()


func _process(delta:float) -> void:
	if not playing:return
	var before := floori(time*Film.FPS)
	time += delta
	if time>=doc.duration:
		time = doc.duration
		_pause()
	elif floori(time*Film.FPS)!=before:
		_show_frame()
		stage.sync_audio(time)


func _seek(t:float) -> void:
	_pause()
	time = clampf(Film.frame(t),0,doc.duration)
	_show_frame()


func _step(frames:int) -> void:
	_seek(time+frames/Film.FPS)


func _grid() -> void:
	canvas.grid = not canvas.grid
	UI.paint(grid_button,2 if canvas.grid else 3)
	canvas.queue_redraw()


func _select(id:int) -> void:
	_pause()
	if _item(id).is_empty():return
	_brush("")
	selected = id
	_refresh()


func _brush(asset:String) -> void:
	canvas.brush = asset
	library.mark(asset)
	canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS if not asset.is_empty() else Control.CURSOR_ARROW
	canvas.queue_redraw()


func _snapshot() -> Dictionary:
	return {"doc":doc.duplicate(true),"t":time,"selection":selected,"revision":revision}


func _remember() -> void:
	_pause()
	history.push_back(_snapshot())
	if history.size()>60:history.pop_front()
	future.clear()
	serial += 1
	revision = serial
	_buttons()


func _restore(state:Dictionary) -> void:
	canvas.cancel()
	doc = state.doc
	time = state.t
	selected = state.selection
	revision = state.revision
	_refresh(true)


func _undo() -> void:
	if history.is_empty():return
	_pause()
	future.push_back(_snapshot())
	_restore(history.pop_back())


func _redo() -> void:
	if future.is_empty():return
	_pause()
	history.push_back(_snapshot())
	_restore(future.pop_back())


func _duration(value:float) -> void:
	_pause()
	var last := 1.0
	for item in doc.layers:
		if item.has("start"):
			last = maxf(last,item.start+1/Film.FPS)
		else:
			for track:Array in item.tracks.values():
				if not track.is_empty():last = maxf(last,track.back().t)
	var target := Film.frame(value)
	if target<last-0.00001:
		_toast("请先移动末尾的关键帧或片段，最短时长 %.2f 秒" % last)
		length_box.set_value_no_signal(doc.duration)
		return
	if is_equal_approx(target,doc.duration):return
	_remember()
	doc.duration = target
	time = minf(time,doc.duration)
	_refresh()


func _paint(cell:String,asset:String) -> void:
	if asset.is_empty():doc.tiles.erase(cell)
	else:doc.tiles[cell] = asset
	stage.floor_layer.queue_redraw()
	stage.seek(time)


func _layout(open:bool) -> void:
	if key_panel.visible==open:return
	_brush("")
	canvas.cancel()
	key_panel.visible = open
	details_title.visible = open
	details_tip.visible = open
	library.visible = not open
	inspector.position.x = 508 if open else 828
	monitor.position = Vector2(14,86) if open else Vector2(204,50)
	monitor.size = Vector2(480,270) if open else Vector2(608,342)
	canvas.position = monitor.position
	canvas.size = monitor.size
	notice.position = Vector2(16,318) if open else Vector2(250,352)
	notice.size.x = 476 if open else 516
	notice.hide()


func _details(open:bool,channel:="") -> void:
	_pause()
	var item := _item()
	if not item.has("tracks"):return
	_layout(open)
	if open:
		key_panel.sync(item,time,doc.duration)
		if not channel.is_empty():key_panel.channel = channel
	_refresh()


func _pose(point:Dictionary,channel:String) -> void:
	# 舞台传入当前可见的姿态。整体模式只把这次手势的差值写入节点基准。
	var item := _item()
	if key_panel.visible and not item.tracks[channel].is_empty():
		key_panel.channel = channel
		Film.record(item,channel,time,point)
	else:
		var pose := Film.sample(item,time)
		for field in Film.PARTS[channel]:
			if channel=="scale":
				item.base[field] = clampf(item.base[field]*point[field]/pose[field],0.02,30)
			else:
				item.base[field] += point[field]-pose[field]
	_refresh()


func _animation_toggle(channel:String) -> void:
	_pause()
	var item := _item()
	if item.locked:return
	if item.tracks[channel].is_empty():
		_add_key(channel)
		return
	clear_channel = channel
	clear_dialog.dialog_text = "关闭「%s」动画会移除这一项的 %d 个关键帧。\n整段将使用当前值，其他属性不变。"%[Film.CHANNELS[channel],item.tracks[channel].size()]
	clear_dialog.popup_centered()


func _disable_channel() -> void:
	var item := _item()
	if item.locked or not item.has("tracks") or not item.tracks.has(clear_channel):return
	_remember()
	Film.clear_track(item,clear_channel,time)
	_refresh()


func _add_key(channel:String) -> void:
	_pause()
	var item := _item()
	if item.locked or not item.has("tracks") or not item.tracks.has(channel):return
	var points:Array = item.tracks[channel]
	if Film.index_at(points,time)>=0:return
	_remember()
	var pose := Film.sample(item,time)
	if points.is_empty() and time>0:
		Film.record(item,channel,0,pose)
	Film.record(item,channel,time,pose)
	_details(true,channel)


func _toggle_key(channel:String) -> void:
	var item := _item()
	if Film.index_at(item.tracks[channel],time)>=0:_cut(channel,time)
	else:_add_key(channel)


func _curve(channel:String,value:String) -> void:
	_pause()
	var item := _item()
	if item.locked or channel in Film.STEPS:return
	var track:Array = item.tracks[channel]
	if track.is_empty():return
	var p:Dictionary = track[Film._left(track,time)]
	if p.curve==value:return
	_remember()
	p.curve = value
	_refresh()


func _edit(field:String,value:Variant) -> void:
	_pause()
	var item := _item()
	if item.locked and field!="locked":return
	if field in ["name","visible","locked"] or not item.has("tracks"):
		if field=="start":
			_move_clip(item.id,value)
			return
		if field=="name":
			value = value.strip_edges()
			if value.is_empty():value = item.name
		if field=="offset":
			value = minf(value,maxf(0,archive.sound(item.asset).get_length()-0.01))
		if value==item[field]:
			_refresh()
			return
		_remember()
		item[field] = value
		_refresh()
		return
	var channel := Film.property_of(field)
	if not item.tracks.has(channel):return
	var active:bool = not item.tracks[channel].is_empty()
	if active and channel in Film.STEPS and not key_panel.visible:_details(true,channel)
	var animate := key_panel.visible and active
	var point:Dictionary = Film.sample(item,time) if animate else item.base
	_remember()
	if field=="scale":
		point.sx = value
		point.sy = value
	else:
		point[field] = value
	if key_panel.visible:key_panel.channel = channel
	if animate:Film.record(item,channel,time,point)
	_refresh()


func _move_key(channel:String,from:float,to:float) -> void:
	_pause()
	var item := _item()
	if item.locked:return
	var points:Array = item.tracks[channel]
	var i := Film.index_at(points,from)
	to = clampf(Film.frame(to),0,doc.duration)
	if i<0 or is_equal_approx(from,to):return
	if Film.index_at(points,to)>=0:
		_toast("该属性在这里已有关键帧，请选相邻的空帧")
		return
	_remember()
	var point:Dictionary = points.pop_at(i)
	point.t = to
	Film.insert(points,point)
	time = to
	_refresh()


func _cut(channel:String,at:float) -> void:
	_pause()
	var item := _item()
	if item.locked:return
	var points:Array = item.tracks[channel]
	var i := Film.index_at(points,at)
	if i<0:return
	_remember()
	if points.size()==1:Film.clear_track(item,channel,at)
	else:points.remove_at(i)
	_refresh()


func _move_clip(id:int,at:float) -> void:
	var item := _item(id)
	if item.is_empty() or item.locked or not item.has("start"):return
	at = clampf(Film.frame(at),0,doc.duration-1/Film.FPS)
	if not is_equal_approx(at,item.start):
		_remember()
		item.start = at
	selected = id
	time = at
	_refresh()


func _preset(index:int) -> void:
	_pause()
	var item := _item()
	if index!=7 and (item.kind not in ["actor","prop","effect"] or not item.visible):
		_toast("请先在舞台或时间轴选一个可见的演员、道具或特效")
		return
	var target:Dictionary = doc.layers[0] if index>=6 else item
	if target.locked:
		_toast("请先解锁所选图层")
		return
	var points:Array
	if index==7:points = Presets.shot(target,time,{},Rect2())
	elif index==6:points = Presets.shot(target,time,item,stage.boxes[item.id])
	else:points = Presets.act(item,time,index)
	var end:float = points.back().t
	if end>doc.duration:
		_toast("剩余时间太短，请将时长增加至 %.2f 秒" % end)
		return
	var affected:Array[String] = []
	for channel in Film.CAMERA_CHANNELS:
		if not Film.varies(points,channel):continue
		for p in target.tracks[channel]:
			if p.t>time+0.0001 and p.t<=end+0.0001:
				_toast("「%s」已有关键帧，请选一段空白时间" % Film.CHANNELS[channel])
				return
		affected.append(channel)
	if affected.is_empty():
		_toast("已是目标构图，无需添加关键帧")
		return
	_remember()
	_brush("")
	for channel in affected:
		for point in points:
			Film.record(target,channel,point.t,point,point.get("curve",Film.curve_at(target,channel,point.t)))
	selected = target.id
	if key_panel.visible:key_panel.channel = affected.front()
	_refresh()
	_toast("已加入「%s」，%s" % [Presets.NAMES[index],"点播放查看" if mobile else "按空格播放"])


func _next_id() -> int:
	var id := 1
	for item in doc.layers:id = maxi(id,item.id)
	return id+1


func _command(code:String) -> void:
	_pause()
	if code=="details":
		_details(not key_panel.visible)
		return
	var item := _item()
	if item.locked:return
	var index:int = doc.layers.find(item)
	match code:
		"key":
			if key_panel.visible:_add_key(key_panel.channel)
			elif item.has("tracks"):_toast("先在「效果控件」里选择要打关键帧的属性")
			return
		"remove":
			if index<=0:return
			_remember()
			doc.layers.remove_at(index)
			selected = doc.layers[mini(index,doc.layers.size()-1)].id
		"copy":
			if item.kind in ["background","camera"] or doc.layers.size()>=LIMIT:return
			_remember()
			var copy:Dictionary = item.duplicate(true)
			copy.name += " 副本"
			copy.id = _next_id()
			if copy.has("base"):
				copy.base.x += 32.0
				copy.base.y += 18.0
			doc.layers.insert(index,copy)
			selected = copy.id
		"up","down":
			var target := index+(-1 if code=="up" else 1)
			if index<1 or target<1 or target>=doc.layers.size() or item.kind=="background" or doc.layers[target].kind=="background":return
			_remember()
			doc.layers.remove_at(index)
			doc.layers.insert(target,item)
		_:return
	_refresh(true)


func _add(kind:String,asset:String,title:="") -> void:
	_pause()
	if kind=="file":
		_choose(asset)
		return
	if kind=="brush":
		_brush(asset)
		return
	_brush("")
	var last:Dictionary = doc.layers.back()
	var replace:bool = kind=="background" and last.kind=="background"
	if replace and last.locked:
		_toast("先解锁背景，再更换图片")
		return
	if not replace and doc.layers.size()>=LIMIT:
		_toast("此工程已达到 200 条轨道上限")
		return
	var id := _next_id()
	var layer:Dictionary
	var start := minf(time,doc.duration-1/Film.FPS)
	match kind:
		"effect":
			var center := stage.camera_pose.affine_inverse()*(Film.HERE-Vector2(0,100))
			layer = Film.effect(id,asset,center,start,minf(doc.duration,start+1.5))
		"actor","prop":
			var point := stage.camera_pose.affine_inverse()*(Film.HERE+Vector2(0,92 if kind=="actor" else 0))
			var factor := 1.9 if kind=="actor" else 1.0
			if title.is_empty():title = Actor.ITEMS[asset] if kind=="actor" else Film.PROPS[asset][0]
			layer = Film.layer(id,kind,title,asset,[Film.key(0,point,factor)])
		"subtitle":
			layer = Film.clip(id,kind,"字幕","",start,minf(2.5,doc.duration-start),"在右侧输入台词")
		"audio":
			var sound := archive.sound(asset)
			if not sound or sound.get_length()<0.001:
				_toast("无法读取音频时长")
				return
			if title.is_empty():title = Film.SOUNDS[asset][0]
			layer = Film.clip(id,kind,title,asset,start,minf(sound.get_length(),doc.duration-start))
		"background":
			if title.is_empty():title = Film.SCENES[asset][0]
			layer = Film.layer(id,kind,title,asset,[Film.key(0,Film.HERE)])
		_:return
	_remember()
	if kind=="background":
		if replace:doc.layers.pop_back()
		doc.layers.append(layer)
	else:
		doc.layers.insert(1,layer)
	if layer.has("start") or kind=="effect":time = start
	selected = id
	_layout(false)
	_refresh(true)


func _reset(data:Dictionary,storage:Archive,file:String,selection:int) -> void:
	_pause()
	notice.hide()
	canvas.cancel()
	_layout(false)
	history.clear()
	future.clear()
	revision = 0
	saved_revision = 0
	path = file
	archive = storage
	doc = data
	time = 0
	selected = selection
	_brush("")
	library.choose(2 if data.layers.size()==1 else 0)
	_refresh(true)


func _request(code:String) -> void:
	_pause()
	if saved_revision!=revision:
		pending = code
		confirm.popup_centered()
	else:
		_proceed(code)


func _proceed(code:String) -> void:
	match code:
		"new":_reset(Film.blank(),Archive.new(),"",1)
		"demo":_reset(Film.demo(),Archive.new(),"",2)
		"open":_choose("open")
		"drop":_open(drop_path)
		"exit":get_tree().change_scene_to_file(MENU)
		"quit":get_tree().quit()


func _choose(mode:String) -> void:
	_pause()
	if mobile and mode=="export":
		_export_hint()
		return
	picking = mode
	if mobile:
		if MobileFiles.native_available() and mode not in ["open","save"]:
			_system_picker()
			return
		if not MobileFiles.prepare_local(chooser):
			picking = ""
			_message("工程目录不可用","请检查应用的可用存储空间。")
			return
	chooser.file_mode = FileDialog.FILE_MODE_SAVE_FILE if mode in ["save","export"] else FileDialog.FILE_MODE_OPEN_FILE
	chooser.title = {"open":"打开剧场工程","save":"保存剧场工程","export":"导出视频（请使用新文件名）",
		"background":"导入背景","prop":"导入图片道具","audio":"导入配音或音效"}[mode]
	if mobile:chooser.title += "  ·  应用内文件"
	chooser.current_file = ""
	var base := path.get_file().get_basename() if path else "植物剧场"
	match mode:
		"open","save":
			chooser.filters = PackedStringArray(["*.pstage ; 植物剧场工程"])
			if mode=="save":chooser.current_file = base+".pstage"
		"export":
			chooser.filters = PackedStringArray(["*.mp4 ; MP4 视频"])
			chooser.current_file = base+".mp4"
		"audio":chooser.filters = PackedStringArray(["*.wav,*.mp3,*.ogg ; 音频"])
		_:chooser.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; 图片"])
	chooser.popup_centered_ratio(0.8)
	if mobile:
		chooser.ok_button_text = "保存" if mode=="save" else "打开"


func _system_picker() -> void:
	chooser.hide()
	if not MobileFiles.pick(picking,path,_system_file):
		picking = ""
		_message("系统文件不可用","请尝试使用应用内的工程目录。")


func _system_file(ok:bool,files:PackedStringArray,_filter:int) -> void:
	var mode := picking
	picking = ""
	if not ok or files.is_empty() or mode.is_empty():return
	# 系统返回的是文档 URI，不可拼接扩展名、临时文件名或当作普通目录。
	var uri := files[0]
	match mode:
		"open":_open(uri,true)
		"save":
			var error := MobileFiles.save_copy(uri,archive,doc)
			if not error.is_empty():
				_message("未能保存到系统文件",error)
				return
			path = ""
			saved_revision = revision
			_buttons()
			_toast("已保存到系统文件，下次保存可另选位置")
		_:
			_import(mode,uri)


func _open(file:String,external:=false) -> void:
	var storage := Archive.new()
	var data := storage.read(file,Actor.ITEMS)
	if data.is_empty():
		_message("未能打开工程",storage.error)
		return
	_reset(data,storage,"" if external else file,data.layers[1].id if data.layers.size()>1 else 1)
	_toast("已打开系统工程，保存时可另选位置" if external else "已打开  "+file.get_file())


func _save() -> void:
	_pause()
	if path.is_empty():_choose("save")
	else:_write(path)


func _write(file:String) -> void:
	if not archive.save(file,doc):
		_message("未能保存工程",archive.error)
		return
	path = file
	saved_revision = revision
	_buttons()
	_toast("已保存  "+file.get_file())


var drop_path := ""


func _drop(files:PackedStringArray) -> void:
	if rendering or not picking.is_empty() or clear_dialog.visible or info.visible or confirm.visible or big.visible:return
	for file in files:
		var ext := file.get_extension().to_lower()
		if ext=="pstage":
			drop_path = file
			_request("drop")
			return
		if ext in Archive.PICTURES:_import("background" if library.tab==2 else "prop",file)
		elif ext in Archive.AUDIO:_import("audio",file)


func _import(kind:String,file:String) -> void:
	var external := mobile and file.begins_with("content://")
	var ext := MobileFiles.media_type(file) if external else file.get_extension().to_lower()
	if ext not in (Archive.AUDIO if kind=="audio" else Archive.PICTURES):
		_toast("文件格式和所选素材类型不匹配")
		return
	var media := archive.add_media(file,ext)
	if media.is_empty():
		_message("导入失败",archive.error)
		return
	var title := file.get_file().get_basename()
	if external:title = {"background":"背景图片","prop":"图片道具","audio":"录音"}[kind]
	_add(kind,media,title)


func _file(file:String) -> void:
	var mode := picking
	picking = ""
	match mode:
		"open":_open(file)
		"save":_write(file if file.get_extension().to_lower()=="pstage" else file+".pstage")
		"export":_render(file if file.get_extension().to_lower()=="mp4" else file+".mp4")
		_:
			if not mode.is_empty():_import(mode,file)


func _render(file:String) -> void:
	if mobile:
		_export_hint()
		return
	if rendering:return
	_pause()
	rendering = true
	cover.show()
	progress.value = 0
	status.text = "准备画面与声音…"
	var result := await exporter.render(view,stage.seek,doc.duration,stage.audio_clips(),file)
	cover.hide()
	rendering = false
	_show_frame()
	if result.is_empty():_message("视频已导出",file)
	elif result==exporter.CANCELLED:_toast(result)
	else:_message("导出提示",result)


func android_back() -> void:
	if not mobile:return
	# 先退出临时操作，再按未保存保护流程返回小游戏。
	for dialog in [clear_dialog,confirm,info,chooser]:
		if dialog.visible:
			dialog.hide()
			if dialog==chooser:picking = ""
			return
	if not picking.is_empty():return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		focus.release_focus()
	elif big.visible or playing:_pause()
	elif key_panel.visible:_details(false)
	elif not canvas.brush.is_empty():
		canvas.cancel()
		_brush("")
	else:_request("exit")


func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_PAUSED and mobile and is_node_ready():
		canvas.cancel()
		_pause()


func _input(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and length_box:
		var edit := length_box.get_line_edit()
		if edit.has_focus() and not edit.get_global_rect().has_point(event.position):
			edit.release_focus()
	if not event is InputEventKey or not event.pressed:return
	var key:int = event.keycode
	if rendering:
		if key==KEY_ESCAPE:exporter.cancel()
		get_viewport().set_input_as_handled()
		return
	if clear_dialog.visible or info.visible or confirm.visible or not picking.is_empty():return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		if event.ctrl_pressed and key==KEY_S:
			focus.release_focus()
		else:
			if key==KEY_ESCAPE:focus.release_focus()
			return
	if big.visible:
		if key==KEY_ESCAPE or key==KEY_SPACE:_pause()
	elif event.ctrl_pressed:
		match key:
			KEY_Z:
				if event.shift_pressed:_redo()
				else:_undo()
			KEY_Y:_redo()
			KEY_N:_request("new")
			KEY_O:_request("open")
			KEY_S:
				if event.shift_pressed:_choose("save")
				else:_save()
			KEY_D:_command("copy")
			_:return
	elif not event.echo or key in [KEY_LEFT,KEY_RIGHT]:
		match key:
			KEY_ESCAPE:
				_pause()
				if key_panel.visible:_details(false)
				_brush("")
			KEY_SPACE:_toggle()
			KEY_LEFT:_step(-1)
			KEY_RIGHT:_step(1)
			KEY_HOME:_seek(0)
			KEY_END:_seek(doc.duration)
			KEY_DELETE:
				if key_panel.visible:_cut(key_panel.channel,time)
				else:_command("remove")
			KEY_K:_command("key")
			KEY_F1:_help()
			_:return
	get_viewport().set_input_as_handled()
