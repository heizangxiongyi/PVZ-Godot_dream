extends Control
## 主时间轴只展示片段。音频和字幕拖动时仅预览，松开后交给主控记一次撤销。

signal seek_requested(time: float)
signal selected(id: int)
signal clip_moved(id: int, start: float)

const FPS := 24.0
const RULER := 24.0
const INDENT := 10.0
const SCROLL := 10.0
const BG := Color("#131d23")
const ROW := Color("#1b2931")
const FOCUS := Color("#29463f")
const MINT := Color("#78e1b3")
const GOLD := Color("#ffcb72")
const INK := Color("#e3ebef")
const MUTED := Color("#92a9b6")
const TINT := {
	"camera":Color("#87bbfa"), "actor":MINT, "image":Color("#8fd3dc"), "background":Color("#8fd3dc"),
	"effect":Color("#ff9db9"), "prop":Color("#efaa88"), "subtitle":Color("#eed184"), "audio":Color("#c2abfa")
}
const TYPE_NAME := {"camera":"摄影机", "actor":"演员", "image":"图片", "background":"背景", "effect":"特效", "prop":"道具", "subtitle":"字幕", "audio":"音频"}

enum Drag { NONE, HEAD, CLIP, VERTICAL, HORIZONTAL, ROWS }
var _mobile := preload("res://scripts/theater/ui.gd").mobile()
var _layers: Array = []
var _duration := 1.0
var _time := 0.0
var _selected := -1
var _zoom := 1.0
var _left := 0.0
var _first := 0
var _hover := Vector2(-1,-1)
var _drag := Drag.NONE
var _track := -1
var _origin := 0.0
var _target := 0.0
var _grab := 0.0
var _press_x := 0.0
var _press_y := 0.0
var _moved := false
var _font := SystemFont.new()


func _ready() -> void:
	_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():
		if _drag == Drag.NONE:
			_hover = Vector2(-1,-1)
			queue_redraw()
	)
	resized.connect(_resized)
	visibility_changed.connect(_cancel_drag)
	get_window().focus_exited.connect(_cancel_drag)
	set_process(false)
	_resized()


func sync(layers: Array, duration: float, selection: int, time: float) -> void:
	var reveal := _selected != selection or _layers.is_empty()
	_layers = layers
	_selected = selection
	_duration = maxf(1.0/FPS,duration)
	_zoom = clampf(_zoom,1.0,_max_zoom())
	_limit_view()
	if reveal:
		_reveal_selection()
	playhead(time)
	queue_redraw()


func playhead(time: float) -> void:
	var at := clampf(time,0.0,_duration)
	if is_equal_approx(at,_time):
		return
	_time = at
	if _drag == Drag.NONE:
		if _time < _left:
			_left = maxf(0.0,_time-_span()*0.12)
		elif _time > _left + _span():
			_left = minf(_duration-_span(),_time-_span()*0.15)
	queue_redraw()


func zoom_by(factor: float) -> void:
	_zoom_at(factor,clampf(_x(_time),_start(),_end()))


func _zoom_at(factor: float, x: float) -> void:
	var anchor := _seconds(x)
	_zoom = clampf(_zoom*factor,1.0,_max_zoom())
	_left += anchor-_seconds(x)
	_limit_view()
	_reveal_selection()
	queue_redraw()


func _max_zoom() -> float:
	# 最大倍率下，一帧仍有足够的空间被单独拖拽。
	return maxf(1.0,32.0*FPS*_duration/(_end()-_start()))


func _header() -> float:
	return clampf(roundf(size.x*0.15),125.0,190.0)


func _start() -> float:
	return _header()+INDENT


func _end() -> float:
	return maxf(_start()+1.0,size.x-SCROLL-INDENT)


func _span() -> float:
	return _duration/_zoom


func _x(t: float) -> float:
	return _start() + (t-_left)/_span()*(_end()-_start())


func _seconds(x: float) -> float:
	return _left + (x-_start())/(_end()-_start())*_span()


func _snap(t: float) -> float:
	return clampf(roundf(t*FPS)/FPS,0.0,_duration)


func _bottom() -> float:
	return size.y - (SCROLL if _zoom > 1.0 else 0.0)


func _count() -> int:
	return maxi(1,floori((_bottom()-RULER)/22.0))


func _height() -> float:
	return maxf(1.0,(_bottom()-RULER)/_count())


func _row(y: float) -> int:
	if y < RULER or y >= _bottom():
		return -1
	var index := _first+floori((y-RULER)/_height())
	return index if index < _layers.size() else -1


func _limit_view() -> void:
	_left = clampf(_left,0.0,_duration-_span())
	_first = clampi(_first,0,maxi(0,_layers.size()-_count()))


func _resized() -> void:
	_zoom = clampf(_zoom,1.0,_max_zoom())
	_limit_view()
	_reveal_selection()
	queue_redraw()


func _reveal_selection() -> void:
	for i in _layers.size():
		if _layers[i].id == _selected:
			_first = clampi(_first,i-_count()+1,i)
			return


func _vertical_thumb() -> Rect2:
	var height := _bottom()-RULER
	var length := maxf(16.0,height*_count()/_layers.size())
	var top := RULER + (height-length)*_first/(_layers.size()-_count())
	return Rect2(size.x-8,top,6,length)


func _horizontal_thumb() -> Rect2:
	var width := _end()-_start()
	var length := maxf(28.0,width/_zoom)
	var left := _start() + (width-length)*_left/(_duration-_span())
	return Rect2(left,size.y-8,length,6)


func _hit_clip(layer: Dictionary, mouse_x: float) -> bool:
	if layer.kind not in ["audio","subtitle"] or layer.get("locked",false):
		return false
	return mouse_x >= _x(layer.start) and mouse_x <= _x(layer.start+layer.length)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover = event.position
		if _drag != Drag.NONE:
			_drag_to(event.position)
		_cursor(event.position)
		queue_redraw()
	elif event is InputEventMouseButton:
		_hover = event.position
		if event.pressed:
			_press(event)
		elif event.button_index == MOUSE_BUTTON_LEFT and _drag != Drag.NONE:
			_drag_to(event.position)
			_finish_drag()
			_cursor(event.position)
		accept_event()
		queue_redraw()


func _press(event: InputEventMouseButton) -> void:
	var p := event.position
	if _drag != Drag.NONE:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_cancel_drag()
		return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]:
		var dir := 1 if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_RIGHT] else -1
		if event.ctrl_pressed:
			_zoom_at(pow(1.25,-dir),clampf(p.x,_start(),_end()))
		elif event.shift_pressed or event.button_index in [MOUSE_BUTTON_WHEEL_LEFT,MOUSE_BUTTON_WHEEL_RIGHT]:
			_left += dir*_span()*0.12
		else:
			_first += dir
		_limit_view()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if _zoom > 1.0 and p.y >= _bottom():
		var bar := _horizontal_thumb()
		_drag = Drag.HORIZONTAL
		_grab = p.x-bar.position.x if bar.grow(3).has_point(p) else bar.size.x*0.5
		_drag_to(p)
		return
	if p.x >= size.x-SCROLL and p.y >= RULER and _layers.size() > _count():
		var bar := _vertical_thumb()
		_drag = Drag.VERTICAL
		_grab = p.y-bar.position.y if bar.grow(3).has_point(p) else bar.size.y*0.5
		_drag_to(p)
		return
	var index := _row(p.y)
	var t := _snap(_seconds(p.x))
	_press_x = p.x
	_moved = false
	if index >= 0:
		var layer: Dictionary = _layers[index]
		_track = layer.id
		if _mobile and p.x < _header():
			_drag = Drag.ROWS
			_press_y = p.y
			_grab = _first
			return
		if p.x >= _header() and _hit_clip(layer,p.x):
			_drag = Drag.CLIP
			_origin = layer.start
			_target = _origin
			_grab = _seconds(p.x)-_origin
		selected.emit(_track)
	if p.x < _header():
		return
	if _drag == Drag.NONE:
		_drag = Drag.HEAD
	seek_requested.emit(t)
	set_process(_zoom > 1.0)


func _process(delta: float) -> void:
	# 拖到时间窗两端时慢速滚动，允许跨出已放大的可见范围。
	if not _moved or _zoom <= 1.0:
		return
	var outside := _hover.x-clampf(_hover.x,_start(),_end())
	if is_zero_approx(outside):
		return
	_left += clampf(outside/50.0,-1.0,1.0)*delta*_span()
	_limit_view()
	_drag_to(_hover)
	queue_redraw()


func _drag_to(p: Vector2) -> void:
	if _drag == Drag.ROWS:
		_moved = _moved or absf(p.y-_press_y)>6
		_first = roundi(_grab+(_press_y-p.y)/_height())
		_limit_view()
		return
	if _drag == Drag.VERTICAL and _layers.size() > _count():
		var span := _bottom()-RULER-_vertical_thumb().size.y
		_first = roundi((p.y-RULER-_grab)/maxf(span,1)*(_layers.size()-_count()))
		_limit_view()
		return
	if _drag == Drag.HORIZONTAL and _zoom > 1.0:
		var span := _end()-_start()-_horizontal_thumb().size.x
		_left = (p.x-_start()-_grab)/maxf(span,1)*(_duration-_span())
		_limit_view()
		return
	_moved = _moved or absf(p.x-_press_x)>(5.0 if _mobile else 2.0)
	if not _moved:
		return
	var t := _seconds(clampf(p.x,_start(),_end()))
	if _drag == Drag.HEAD:
		if not is_equal_approx(_snap(t),_time):
			seek_requested.emit(_snap(t))
	elif _drag == Drag.CLIP:
		_target = minf(_snap(t-_grab),maxf(0.0,_duration-1.0/FPS))


func _finish_drag() -> void:
	var mode := _drag
	_cancel_drag()
	if mode==Drag.ROWS:
		if not _moved:selected.emit(_track)
		return
	if not _moved or is_equal_approx(_origin,_target):
		return
	if mode == Drag.CLIP:
		clip_moved.emit(_track,_target)


func _cancel_drag() -> void:
	_drag = Drag.NONE
	set_process(false)
	queue_redraw()


func _cursor(p: Vector2) -> void:
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	var index := _row(p.y)
	if _drag == Drag.CLIP:
		mouse_default_cursor_shape = Control.CURSOR_DRAG
	elif p.x >= _header() and p.y < RULER:
		mouse_default_cursor_shape = Control.CURSOR_HSIZE
	elif index >= 0:
		var layer: Dictionary = _layers[index]
		if p.x < _header():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		elif _hit_clip(layer,p.x):
			mouse_default_cursor_shape = Control.CURSOR_DRAG


func _get_tooltip(at_position: Vector2) -> String:
	if _drag != Drag.NONE:
		return ""
	if at_position.y < RULER:
		return "拖动定位　Ctrl + 滚轮缩放　Shift + 滚轮平移"
	var index := _row(at_position.y)
	if index < 0:
		return ""
	var layer: Dictionary = _layers[index]
	if at_position.x < _header() or layer.get("locked",false):
		var status := "　已锁定" if layer.get("locked",false) else ""
		return TYPE_NAME.get(layer.kind,"图层")+"　"+layer.name+status
	if _hit_clip(layer,at_position.x):
		var title := str(layer.get("text","")) if layer.kind == "subtitle" else str(layer.name)
		return title.left(100)+"\n拖动调整片段起点"
	return ""


func _label(value: String, x: float, center_y: float, width: float, color: Color, px := 13) -> void:
	if width < 5.0:
		return
	var baseline := roundf(center_y+(_font.get_ascent(px)-_font.get_descent(px))*0.5)
	draw_string(_font,Vector2(roundf(x),baseline),value,HORIZONTAL_ALIGNMENT_LEFT,width,px,color)


func _icon(kind: String, p: Vector2, c: Color) -> void:
	match kind:
		"camera":
			draw_rect(Rect2(p-Vector2(7,4),Vector2(9,9)),c,false,1.6)
			draw_colored_polygon(PackedVector2Array([p+Vector2(2,0),p+Vector2(7,-4),p+Vector2(7,5)]),c)
		"actor":
			draw_circle(p+Vector2(0,-3),3.5,c,true,-1,true)
			draw_arc(p+Vector2(0,6),5.5,PI,TAU,16,c,2.6,true)
		"image","background":
			draw_rect(Rect2(p-Vector2(7,5),Vector2(14,11)),c,false,1.3)
			draw_circle(p+Vector2(3,-2),1.6,c)
			draw_polyline(PackedVector2Array([p+Vector2(-6,5),p+Vector2(-2,0),p+Vector2(3,5)]),c,1.6,true)
		"audio":
			for i in 5:
				var half: float = [2,5,7,4,2][i]
				draw_rect(Rect2(p+Vector2(i*3-7,-half),Vector2(2,2*half)),c)
		"subtitle":
			draw_rect(Rect2(p-Vector2(6,6),Vector2(12,2)),c)
			draw_rect(Rect2(p-Vector2(1,5),Vector2(2,11)),c)
		"effect":
			var points := PackedVector2Array()
			for i in 10:
				points.append(p+Vector2.UP.rotated(i*TAU/10.0)*(7.5 if i%2==0 else 3.8))
			draw_colored_polygon(points,c)
		_:
			# 道具箱
			draw_rect(Rect2(p-Vector2(6,4),Vector2(12,10)),c,false,1.4)
			draw_rect(Rect2(p-Vector2(8,6),Vector2(16,3)),c)
			draw_line(p-Vector2(0,4),p+Vector2(0,6),c,1.4)


func _draw_header(layer: Dictionary, cy: float, tint: Color) -> void:
	var show: bool = layer.get("visible",true)
	var locked: bool = layer.get("locked",false)
	if layer.id == _selected:
		draw_rect(Rect2(0,cy-_height()*0.5,3,_height()-1),MINT)
	_icon(layer.kind,Vector2(20,cy),tint)
	var w := _header()-40 - (17 if locked else 0)
	_label(layer.name,37,cy,w,INK if show else MUTED)
	if not show:
		draw_line(Vector2(11,cy+8),Vector2(29,cy-8),MUTED,1.5,true)
	if locked:
		var pt := Vector2(_header()-14,cy)
		draw_arc(pt-Vector2(0,1),3.0,PI,TAU,8,MUTED,1.5,true)
		draw_rect(Rect2(pt-Vector2(4,1),Vector2(8,7)),MUTED)


func _ruler() -> void:
	draw_rect(Rect2(0,0,size.x,RULER),BG)
	_label("滑动翻轨" if _mobile else "轨道",12,RULER/2,_header()-20,INK,13)
	var count := _layers.size()
	var range_text := "%d – %d  /  %d" % [_first+1,mini(_first+_count(),count),count] if count>0 else "0"
	var offset := 73 if _mobile else 56
	_label(range_text,offset,RULER/2,_header()-offset-4,MUTED,12)
	var major := 1
	for step: int in [1,2,3,6,12,24,48,72,120,240,360,720,1440,2880,7200,14400,28800,86400]:
		major = step
		if major*(_end()-_start()) >= 62*_span()*FPS:
			break
	var minor := maxi(1,roundi(major/float(5 if major%5==0 else 4 if major%4==0 else 3)))
	if major%minor != 0:
		minor = 1
	var lo := floori(_left*FPS/minor)*minor
	var hi := ceili((_left+_span())*FPS)
	for frame in range(lo,hi+1,minor):
		var x := roundf(_x(frame/FPS))
		if x < _start()-1 or x > _end()+1:
			continue
		var tick := frame%major == 0
		var h := 8 if tick else 4
		draw_rect(Rect2(x,RULER-h,1,h),MUTED if tick else Color("#526571"))
		if not tick:
			continue
		draw_rect(Rect2(x,RULER,1,_bottom()-RULER),Color("#54788e42"))
		var label := "%ds" % floori(frame/FPS)
		if frame%24 != 0:
			label = "%ds %02df" % [floori(frame/FPS),frame%24]
		var width := _font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
		if x+width+4 < size.x:
			_label(label,x+4,9,width+1,MUTED,11)
		elif x >= _end()-2 and width < 36:
			_label(label,x-width-2,9,width+1,MUTED,11)


func _segment(a: float, b: float, cy: float, color: Color, label: String, focused: bool, movable := false) -> void:
	if b <= a or _x(b) <= _start() or _x(a) >= _end():
		return
	var left := roundf(maxf(_start(),_x(a)))
	var right := roundf(minf(_end(),_x(b)))
	var w := maxf(1,right-left)
	var h := floorf(_height()*0.5)-2
	var rect := Rect2(left,cy-h,w,2*h)
	var hover := rect.has_point(_hover) and _drag == Drag.NONE
	var fill := 0.32 if focused else 0.26 if hover else 0.18
	draw_rect(rect,Color(color,fill))
	draw_rect(Rect2(left,cy-h,minf(3,w),2*h),color)
	if focused:
		draw_rect(rect.grow(-0.5),Color(color,0.9),false,1.0)
	else:
		draw_rect(Rect2(left,cy-h,w,1),Color(color,0.5))
	if movable and w >= 28:
		for dx in [7,10]:
			draw_rect(Rect2(left+dx,cy-4,1,8),Color(color,0.8))
	var padding := 16 if movable else 9
	if w > padding+10:
		_label(label,left+padding,cy,w-padding-3,color.lightened(0.35),12)


func _draw_track(layer: Dictionary, cy: float, color: Color) -> void:
	var focused: bool = layer.id == _selected
	if layer.kind in ["subtitle","audio"]:
		var moving: bool = layer.id == _track and _drag == Drag.CLIP and _moved
		var start: float = _target if moving else layer.start
		var text := str(layer.get("text",layer.name)).get_slice("\n",0)
		if layer.kind == "audio":
			text = "%s   %.2fs" % [layer.name,layer.length]
		_segment(start,start+float(layer.length),cy,color,text,focused,not layer.get("locked",false))
	elif layer.kind == "effect" and not layer.tracks.alpha.is_empty():
		# 仅显示表情在画面中出现的时段，编辑仍在效果控件内完成。
		var fades:Array = layer.tracks.alpha
		var begin := 0.0 if fades.front().alpha>0 else -1.0
		for i in fades.size():
			var point:Dictionary = fades[i]
			if point.alpha>0:
				if begin<0:
					begin = point.t if i==0 or fades[i-1].curve=="hold" else fades[i-1].t
			elif begin>=0:
				_segment(begin,point.t,cy,color,layer.name,focused)
				begin = -1.0
		if begin>=0:_segment(begin,_duration,cy,color,layer.name,focused)
	elif layer.kind == "actor":
		# 只按动作变化分段，连续的同一动作共用一条色带。
		var actions: Array = layer.tracks.action
		var action: String = layer.base.action if actions.is_empty() else actions.front().action
		var start := 0.0
		for change: Dictionary in actions:
			var next: String = change.get("action","idle")
			if next != action:
				_action(action,start,change.t,cy,color,focused)
				start = change.t
				action = next
		_action(action,start,_duration,cy,color,focused)
	else:
		_segment(0.0,_duration,cy,color,TYPE_NAME.get(layer.kind,"画面"),focused)


func _action(action: String, start: float, end: float, cy: float, tint: Color, focused: bool) -> void:
	if action == "attack":
		_segment(start,end,cy,Color("#ffac80"),"攻击",focused)
	else:
		_segment(start,end,cy,tint,"待机",focused)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),BG)
	var rows := mini(_layers.size()-_first,_count())
	for i in _count():
		var top := roundf(RULER+i*_height())
		var h := roundf(RULER+(i+1)*_height())-top-1.0
		var fill := ROW if i%2==0 else Color("#19252e")
		if i<rows and _layers[i+_first].id == _selected:
			fill = FOCUS
		elif i<rows and _row(_hover.y) == i+_first:
			fill = Color("#243942")
		draw_rect(Rect2(0,top,size.x,h),fill)
	_ruler()
	for i in rows:
		var layer: Dictionary = _layers[i+_first]
		var cy := roundf(RULER+(i+0.5)*_height())
		var color: Color = TINT.get(layer.kind,MINT)
		if not layer.get("visible",true):
			color = Color("#7f929a")
		_draw_header(layer,cy,color)
		_draw_track(layer,cy,color)
	draw_rect(Rect2(_header(),0,1,size.y),Color("#394c55"))
	var x := roundf(_x(_time))
	if x >= _start() and x <= _end():
		draw_rect(Rect2(x-1,RULER-4,2,_bottom()-RULER+4),GOLD)
		var y := RULER-10
		draw_colored_polygon(PackedVector2Array([Vector2(x-6,y),Vector2(x+6,y),Vector2(x+6,y+5),Vector2(x,y+11),Vector2(x-6,y+5)]),GOLD)
	if _layers.size()>_count():
		draw_rect(Rect2(size.x-SCROLL,RULER,SCROLL,_bottom()-RULER),BG)
		draw_rect(_vertical_thumb(),MINT if _drag == Drag.VERTICAL else Color("#45616c"))
	if _zoom > 1.0:
		draw_rect(_horizontal_thumb(),MINT if _drag == Drag.HORIZONTAL else Color("#45616c"))
	if _moved and _drag == Drag.CLIP:
		var label := "%ds %02df" % [floori(_target+0.00001),roundi(_target*FPS)%24]
		var left := clampf(_x(_target)-36.0,_header()+3,size.x-81)
		draw_rect(Rect2(left,1,78,21),GOLD)
		_label(label,left+8,11,67,BG,13)
