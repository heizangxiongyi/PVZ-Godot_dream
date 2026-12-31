extends Control
## 覆盖在取景器上方，所有鼠标位置先换算为输出像素，再用按下时的摄影机反变换还原。
const Film := preload("res://scripts/theater/project.gd")
const UI := preload("res://scripts/theater/ui.gd")
const Stage := preload("res://scripts/theater/stage.gd")
var ratio:float:
	get:return size.x/1280.0

signal picked(id:int)
signal begin_move()
signal moved(point:Dictionary,channel:String)
signal tile(cell:String,asset:String)
signal pause()

var stage:Stage
var item:Dictionary
var time := 0.0
var playing := false
var mobile := UI.mobile()
var brush := ""
var grid := false
var drag := ""
var started := false
var start_mouse := Vector2.ZERO
var inverse := Transform2D.IDENTITY
var initial:Dictionary
var around := Vector2.ZERO
var hover := Vector2i(-1,-1)


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():hover = Vector2i(-1,-1);queue_redraw())
	get_window().focus_exited.connect(cancel)


func cancel() -> void:
	drag = ""
	started = false


func _shape() -> PackedVector2Array:
	return Transform2D.IDENTITY.scaled(Vector2.ONE*ratio)*stage.corners(item.id)


func _handle(poly:PackedVector2Array) -> Vector2:
	var edge := (poly[0]+poly[1])*0.5
	return edge+(edge-poly[3].lerp(poly[2],0.5)).normalized()*(29 if mobile else 19)


func _draw() -> void:
	if playing or item.is_empty():return
	if grid or not brush.is_empty():
		draw_set_transform_matrix(Transform2D.IDENTITY.scaled(Vector2.ONE*ratio)*stage.camera_pose)
		for x in 17:
			draw_line(Vector2(80*x,0),Vector2(80*x,720),Color(1,1,1,0.4))
		for y in 10:
			draw_line(Vector2(0,80*y),Vector2(1280,80*y),Color(1,1,1,0.4))
		if not brush.is_empty() and _valid(hover):
			draw_rect(Rect2(Vector2(hover)*80,Vector2(80,80)),Color(0.65,1,0.8,0.42))
		draw_set_transform_matrix(Transform2D.IDENTITY)
	if not brush.is_empty():return
	if item.kind=="camera":
		draw_rect(Rect2(Vector2.ONE,size-2*Vector2.ONE),UI.GREEN,false,2)
		for fraction in [1.0/3,2.0/3]:
			draw_line(Vector2(size.x*fraction,0),Vector2(size.x*fraction,size.y),Color(1,1,1,.26))
			draw_line(Vector2(0,size.y*fraction),Vector2(size.x,size.y*fraction),Color(1,1,1,.26))
		return
	var poly := _shape()
	if poly.is_empty():return
	var tint := UI.DIM if item.locked else UI.GREEN
	var path := poly.duplicate()
	path.append(poly[0])
	draw_polyline(path,Color(0,0,0,.44),2.5,true)
	draw_polyline(path,tint,1.1,true)
	if item.locked:return
	var radius := 5.0 if mobile else 3.0
	for p in poly:
		draw_rect(Rect2(p-Vector2.ONE*radius,Vector2.ONE*2*radius),tint)
	var handle := _handle(poly)
	draw_line(poly[0].lerp(poly[1],0.5),handle,tint,1.4,true)
	draw_circle(handle,8 if mobile else 5,UI.DARK)
	draw_arc(handle,7 if mobile else 4,0,TAU,18,tint,1.8,true)


func _valid(cell:Vector2i) -> bool:
	return cell.x>=0 and cell.y>=0 and cell.x<16 and cell.y<9


func _paint() -> void:
	if not _valid(hover):return
	var cell := str(hover.y*16+hover.x)
	var asset := brush if drag=="paint" else ""
	if stage.doc.tiles.get(cell,"")==asset:return
	_begin()
	tile.emit(cell,asset)


func _begin() -> void:
	if not started:
		begin_move.emit()
		started = true


func _move(pos:Vector2) -> void:
	if drag in ["paint","erase"]:
		_paint()
		return
	if drag=="" or pos.distance_to(start_mouse)<(4 if mobile else 1) and not started:return
	_begin()
	var offset := inverse.basis_xform((pos-start_mouse)/ratio)
	var p := initial.duplicate()
	match drag:
		"rotate":
			var angle := (start_mouse-around).angle_to(pos-around)
			p.r = clampf(p.r+rad_to_deg(angle),-3600,3600)
		"scale":
			_scale_point(p,pos.distance_to(around)/maxf(1,start_mouse.distance_to(around)))
		_:
			if drag=="camera":offset = -offset
			p.x = clampf(p.x+offset.x,-9999,9999)
			p.y = clampf(p.y+offset.y,-9999,9999)
	moved.emit(p,"rotation" if drag=="rotate" else ("scale" if drag=="scale" else "position"))


func _scale_point(p:Dictionary,factor:float) -> void:
	p.sx = clampf(p.sx*factor,0.02,30)
	p.sy = clampf(p.sy*factor,0.02,30)


func _gui_input(event:InputEvent) -> void:
	if event is InputEventMouseMotion:
		if not brush.is_empty():
			var place:Vector2 = stage.camera_pose.affine_inverse()*(event.position/ratio)
			hover = Vector2i((place/80).floor())
			queue_redraw()
		if not drag.is_empty():_move(event.position)
		return
	if not event is InputEventMouseButton:return
	var button:int = event.button_index
	var mouse:Vector2 = event.position
	if not event.pressed:
		if mobile and button==MOUSE_BUTTON_LEFT and drag=="camera" and not started and mouse.distance_to(start_mouse)<4:
			var id := stage.pick(mouse/ratio)
			if id>0:picked.emit(id)
		if button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:cancel()
		return
	if playing:pause.emit()
	cancel()
	start_mouse = mouse
	inverse = stage.camera_pose.affine_inverse()
	if not brush.is_empty() and button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		hover = Vector2i(((inverse*(mouse/ratio))/80).floor())
		drag = "paint" if button==MOUSE_BUTTON_LEFT and brush!="@erase" else "erase"
		_paint()
		return
	if button==MOUSE_BUTTON_MIDDLE:
		picked.emit(1)
	elif button==MOUSE_BUTTON_LEFT:
		var shape := _shape()
		if not shape.is_empty() and not item.locked:
			if mouse.distance_to(_handle(shape))<=(14 if mobile else 8):drag = "rotate"
			for corner in shape:
				if mouse.distance_to(corner)<(12 if mobile else 7):drag = "scale"
		if drag=="" and item.kind!="camera":
			var id := stage.pick(mouse/ratio)
			if id>0:picked.emit(id)
			elif item.kind!="background":return
		elif item.kind=="camera" and event.double_click:
			var id := stage.pick(mouse/ratio)
			if id>0:picked.emit(id)
	elif button not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:return
	if item.locked or not item.has("tracks"):
		cancel()
		return
	initial = Film.sample(item,time)
	around = (stage.camera_pose*Vector2(initial.x,initial.y))*ratio
	if button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_scale_point(initial,1.06 if button==MOUSE_BUTTON_WHEEL_UP else 1/1.06)
		begin_move.emit()
		moved.emit(initial,"scale")
		return
	if drag=="":drag = "camera" if item.kind=="camera" else "move"
