extends Control
## 与左侧效果控件逐行对齐的属性时间视图。只针对当前对象，独立于主时间轴。
const Film := preload("res://scripts/theater/project.gd")
const UI := preload("res://scripts/theater/ui.gd")
const TOP := 103.0
const STEP := 32.0
const LEFT := 14.0
const RIGHT := 303.0
const PALETTE := [Color("#79e0b5"),Color("#9bc3ff"),Color("#edacfb"),Color("#ffcd79"),Color("#77d6e2"),Color("#ffa48a")]

signal seek_requested(t:float)
signal key_moved(channel:String,from:float,to:float)
signal key_removed(channel:String,t:float)
signal toggle_key(channel:String)
signal curve_changed(channel:String,value:String)
signal closed()

var item := {}
var mobile := UI.mobile()
var channel := "position"
var time := 0.0
var duration := 1.0
var span := 1.0
var start := 0.0
var curve := OptionButton.new()
var heading:Label
var hint:Label
var prev_key:Button
var next_key:Button
var diamond:Button
var drag := ""
var source := -1.0
var dest := -1.0
var pressed_x := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	heading = UI.label(self,"",10,5,130,27,14,UI.GREEN)
	UI.button(self,"−",146,6,30,26,_zoom.bind(2.0),0,"缩小",17)
	UI.button(self,"适配",180,6,47,26,_zoom.bind(0.0),0,"显示整段",13)
	UI.button(self,"＋",231,6,30,26,_zoom.bind(0.5),0,"放大",16)
	UI.button(self,"收起",267,6,46,26,closed.emit,3,"返回整体调整",13)
	prev_key = UI.button(self,"‹",10,37,33,27,_jump.bind(-1),0,"上一个关键帧",18)
	diamond = UI.button(self,"◇",47,37,34,27,_toggle,2,"添加或删除该属性在此刻的关键帧",16)
	next_key = UI.button(self,"›",85,37,33,27,_jump.bind(1),0,"下一个关键帧",18)
	UI.label(self,"曲线",130,37,38,27,13,UI.DIM)
	curve.fit_to_longest_item = false
	curve.focus_mode = Control.FOCUS_NONE
	curve.add_theme_font_size_override("font_size",13)
	curve.tooltip_text = "调整当前属性从左侧关键帧到下一帧的过渡"
	UI.paint(curve,0)
	for code in Film.CURVES:curve.add_item(Film.CURVES[code])
	UI.place(self,curve,168,37,142,27)
	curve.item_selected.connect(func(i):curve_changed.emit(channel,Film.CURVES.keys()[i]))
	hint = UI.label(self,"",8,300,304,42,12,UI.DIM,true)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visibility_changed.connect(_cancel)
	get_window().focus_exited.connect(_cancel)


func _cancel() -> void:
	drag = ""
	queue_redraw()


func sync(data:Dictionary,t:float,total:float) -> void:
	if item.get("id")!=data.id or duration!=total:
		_cancel()
		start = 0
		span = total
		channel = "position"
	item = data
	time = t
	duration = total
	if not item.tracks.has(channel):channel = "position"
	if drag.is_empty() and (t<start or t>start+span):
		start = clampf(t-span/2,0,duration-span)
	var points:Array = item.tracks[channel]
	var key := Film.index_at(points,time)
	heading.text = Film.CHANNELS[channel]+"  ·  "+str(points.size())+" 帧"
	prev_key.disabled = points.is_empty() or points.front().t>=time-0.0001
	next_key.disabled = points.is_empty() or points.back().t<=time+0.0001
	diamond.disabled = item.locked
	diamond.text = "◆" if key>=0 else "◇"
	curve.disabled = item.locked or channel in Film.STEPS or points.is_empty()
	curve.select(Film.CURVES.keys().find(Film.curve_at(item,channel,time)))
	if points.is_empty():curve.select(-1)
	if item.locked:
		hint.text = "图层已锁定"
	elif points.is_empty():
		hint.text = "此属性尚未开启动画，调整会影响整段。\n点击属性旁的秒表开启动画。"
	elif mobile:
		hint.text = "点轨道定位，拖菱形改时间。\n上方 ◇ 加帧、◆ 删帧，＋ / − 缩放时间尺。"
	else:
		hint.text = "按 K 插帧，拖菱形改时间，右键或 Delete 删帧。\n滚轮缩放时间尺，Shift + 滚轮平移。"
	queue_redraw()


func _toggle() -> void:
	toggle_key.emit(channel)


func _jump(direction:int) -> void:
	var points:Array = item.tracks[channel]
	for i in points.size():
		var at:float = points[i if direction>0 else -1-i].t
		if (at-time)*direction>0.0001:
			seek_requested.emit(at)
			return


func _zoom(scale_by:float,anchor:float = -1) -> void:
	if anchor<0:anchor = time
	var u := clampf((anchor-start)/span,0,1)
	span = duration if scale_by==0 else clampf(span*scale_by,0.5,duration)
	start = clampf(anchor-u*span,0,duration-span)
	queue_redraw()


func _x(t:float) -> float:
	return LEFT+(t-start)*(RIGHT-LEFT)/span


func _time(x:float) -> float:
	return clampf(Film.frame(start+(x-LEFT)*span/(RIGHT-LEFT)),0,duration)


func _hit(row:String,x:float) -> float:
	var best := 12.0 if mobile else 8.0
	var found := -1.0
	for p in item.tracks[row]:
		var gap := absf(_x(p.t)-x)
		if gap<best:
			found = p.t
			best = gap
	return found


func _gui_input(event:InputEvent) -> void:
	if item.is_empty():return
	if event is InputEventMouseMotion:
		if drag=="seek":seek_requested.emit(_time(event.position.x))
		if drag=="key":
			dest = _time(event.position.x) if absf(event.position.x-pressed_x)>(5 if mobile else 2) else source
			queue_redraw()
		return
	if not event is InputEventMouseButton:return
	accept_event()
	var pos:Vector2 = event.position
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if drag=="key" and source!=dest:key_moved.emit(channel,source,dest)
			_cancel()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		var dir := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		if event.shift_pressed:
			start = clampf(start+dir*span*0.15,0,duration-span)
			queue_redraw()
		else:_zoom(1.5 if dir>0 else 1/1.5,_time(pos.x))
		return
	if pos.y<68:return
	var row := floori((pos.y-TOP)/STEP)
	var rows := Film.channels(item)
	if row>=rows.size():return
	var at := -1.0
	if row>=0:
		channel = rows[row]
		at = _hit(channel,pos.x)
	if event.button_index==MOUSE_BUTTON_RIGHT:
		if at>=0 and not item.locked:key_removed.emit(channel,at)
		return
	if event.button_index!=MOUSE_BUTTON_LEFT:return
	drag = "seek"
	if at>=0 and not item.locked:
		drag = "key"
		source = at
		dest = at
		pressed_x = pos.x
	seek_requested.emit(at if at>=0 else _time(pos.x))
	if event.double_click and row>=0 and at<0 and not item.locked:
		_cancel()
		_toggle()


func _diamond(x:float,y:float,r:float,color:Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r)]),color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),UI.PANEL)
	draw_rect(Rect2(0,0,1,size.y),UI.LINE)
	if item.is_empty():return
	var rows := Film.channels(item)
	var bottom := TOP+STEP*rows.size()-6
	var distance := 1
	for frames in [1,2,3,6,12,24,48,72,120,240,360,480,720,1440,2400]:
		distance = frames
		if frames*(RIGHT-LEFT)/(span*Film.FPS)>52:break
	draw_rect(Rect2(4,69,size.x-8,27),UI.DARK)
	for i in rows.size():
		var y := TOP+i*STEP
		var tint:Color = PALETTE[i]
		var target := channel==rows[i]
		var rect := Rect2(4,y,size.x-8,27)
		draw_rect(rect,UI.DARK.lerp(tint,0.15) if target else UI.DARK)
		if target:draw_rect(Rect2(4,y,3,27),tint)
		draw_line(Vector2(LEFT,y+13),Vector2(RIGHT,y+13),UI.LINE)
	var first := ceili(start*Film.FPS/distance)
	var last := floori((start+span)*Film.FPS/distance)
	for tick in range(first,last+1):
		var at := tick*distance/Film.FPS
		var x := _x(at)
		var label := "%.2fs" % at if distance<24 else "%ds" % roundi(at)
		draw_string(get_theme_default_font(),Vector2(clampf(x-12,7,273),87),label,HORIZONTAL_ALIGNMENT_LEFT,46,11,UI.DIM)
		draw_line(Vector2(x,91),Vector2(x,bottom),Color(UI.DIM,0.19))
	for i in rows.size():
		var y := TOP+i*STEP+13.0
		var row := rows[i]
		for p in item.tracks[row]:
			var moving:bool = drag=="key" and row==channel and is_equal_approx(p.t,source)
			var x := _x(dest if moving else p.t)
			if x<LEFT-3 or x>RIGHT+3:continue
			_diamond(x,y,7.8,UI.DARK)
			_diamond(x,y,6.0,UI.GOLD if moving or absf(p.t-time)<0.0001 else PALETTE[i])
	var head := _x(dest if drag=="key" else time)
	if head>=LEFT-0.1 and head<=RIGHT+0.1:
		draw_line(Vector2(head,92),Vector2(head,bottom),UI.GOLD,1.4)
		draw_colored_polygon(PackedVector2Array([Vector2(head-5,91),Vector2(head+5,91),Vector2(head,98)]),UI.GOLD)
	draw_line(Vector2(4,297),Vector2(size.x-6,297),UI.LINE)
