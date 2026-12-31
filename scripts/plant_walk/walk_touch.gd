extends Control
## HUD 上的双摇杆。分别捕获触点，不让拖出边界的手指碰到另一个摇杆或编队。
signal fire
signal tapped(point: Vector2)
signal cycle(step: int)

enum Mode { WALK, RAPID, THROW, CHERRY, PASSIVE }
const MOUSE := -2
const FREE := -1
const RADIUS := 60.0
const CARDINAL := [Vector2i.RIGHT,Vector2i(1,1),Vector2i.DOWN,Vector2i(-1,1),
	Vector2i.LEFT,Vector2i(-1,-1),Vector2i.UP,Vector2i(1,-1)]
const MOVE_COLOR := Color("#abf5bf")
const AIM_COLOR := Color("#ffce68")
const DARK := Color("#102923b8")
var mode := Mode.WALK
var slots: Array = []
var caption := ""
var side := 1.0
var _walk_id := FREE
var _shoot_id := FREE
var _walk := Vector2.ZERO
var _aim := Vector2.ZERO
var _preview := false


static func wanted() -> bool:
	return OS.has_feature("android") or "--mobile-preview" in OS.get_cmdline_user_args()


func _ready() -> void:
	_preview = "--mobile-preview" in OS.get_cmdline_user_args()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().focus_exited.connect(cancel)
	resized.connect(cancel)
	visibility_changed.connect(cancel)


func cancel() -> void:
	_walk_id = FREE
	_walk = Vector2.ZERO
	stop_aim()


func stop_aim() -> void:
	_shoot_id = FREE
	_aim = Vector2.ZERO
	queue_redraw()


func aiming() -> bool:
	return _shoot_id != FREE


func direction() -> Vector2i:
	if _walk.length() < 13.0:
		return Vector2i.ZERO
	return CARDINAL[posmod(roundi(_walk.angle() * 4.0 / PI),8)]


func target(origin: Vector2) -> Vector2:
	# 推杆越远瞄得越远。边缘也能回头，轻点中心沿上次朝向开火。
	var delta := _aim if _aim.length() >= 9.0 else Vector2(side * 36.0,0)
	var scale_by := Vector2(maxf(size.x * 0.55,absf(origin.x-size.x*0.5)+size.x*0.5),size.y*0.74)
	return (origin + delta / RADIUS * scale_by).clamp(Vector2.ONE,size - Vector2.ONE)


func _center(right: bool) -> Vector2:
	return Vector2(size.x-(192 if not slots.is_empty() else 102) if right else 102,size.y-136)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var used := false
	if event is InputEventScreenTouch:
		used = _touch(event.index,event.position,event.pressed,event.canceled)
	elif event is InputEventScreenDrag:
		used = _drag(event.index,event.position)
	elif event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		# 首指点头像还会派发一次模拟鼠标按下。头像已按触点处理，不能切两次。
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			for slot: Button in slots:
				if slot.is_visible_in_tree() and slot.get_global_rect().has_point(event.position):
					used = true
					break
	elif _preview and event.device != InputEvent.DEVICE_ID_EMULATION:
		# 在电脑上无需改全局的鼠标模拟触摸设置。
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			used = _touch(MOUSE,event.position,event.pressed,event.canceled)
		elif event is InputEventMouseMotion:
			used = _drag(MOUSE,event.position)
	if used:
		get_viewport().set_input_as_handled()


func _touch(id: int, point: Vector2, pressed: bool, canceled: bool) -> bool:
	if not pressed or canceled:
		if id == _walk_id:
			_walk_id = FREE
			_walk = Vector2.ZERO
		elif id == _shoot_id:
			if not canceled and mode in [Mode.THROW,Mode.CHERRY]:
				fire.emit()
			stop_aim()
		else:
			return false
		queue_redraw()
		return true

	# 头像仍走原有按钮命令。第二根手指不会收到系统模拟的鼠标点击。
	for slot: Button in slots:
		if slot.is_visible_in_tree() and slot.get_global_rect().has_point(point):
			if not slot.disabled:
				slot.pressed.emit()
			return true
	if not caption.is_empty() and Rect2(14,12,245,48).has_point(point):
		cycle.emit(-1 if point.x<75 else 1)
		return true
	if point.distance_to(_center(false)) <= RADIUS + 14:
		if _walk_id == FREE:
			_walk_id = id
			_drag(id,point)
		return true
	if mode != Mode.WALK and point.distance_to(_center(true)) <= RADIUS + 14:
		if not aiming() and mode != Mode.PASSIVE:
			_shoot_id = id
			_drag(id,point)
			if mode == Mode.RAPID:
				fire.emit()
		return true
	# 顶部工具、底部提示与编队面板继续走 GUI。试玩时在地图上单点也能指定落点。
	if mode == Mode.WALK or point.y < 62 or point.y >= size.y - 45:
		return false
	if not slots.is_empty() and point.x >= size.x-110:
		return false
	if not aiming():
		tapped.emit(point)
	return true


func _drag(id: int,point: Vector2) -> bool:
	if id == _walk_id:
		_walk = (point-_center(false)).limit_length(RADIUS)
	elif id == _shoot_id:
		_aim = (point-_center(true)).limit_length(RADIUS)
		if absf(_aim.x)>8:
			side = signf(_aim.x)
	else:
		return false
	queue_redraw()
	return true


func _label(at: Vector2, title: String, color: Color, width:=166.0) -> void:
	var baseline := at+Vector2(-width*0.5,6)
	draw_string_outline(get_theme_default_font(),baseline,title,HORIZONTAL_ALIGNMENT_CENTER,width,16,4,Color("#142821"))
	draw_string(get_theme_default_font(),baseline,title,HORIZONTAL_ALIGNMENT_CENTER,width,16,color)


func _draw() -> void:
	_stick(false,MOVE_COLOR,"移动")
	match mode:
		Mode.RAPID:_stick(true,AIM_COLOR,"按住连射")
		Mode.THROW:_stick(true,AIM_COLOR,"瞄准 · 松手发射")
		Mode.CHERRY:_stick(true,AIM_COLOR,"引爆")
		Mode.PASSIVE:_label(_center(true),"被动能力",Color.WHITE)
	if not caption.is_empty():
		var style := StyleBoxFlat.new()
		style.bg_color = DARK
		style.set_corner_radius_all(15)
		draw_style_box(style,Rect2(14,12,245,48))
		_label(Vector2(136,36),caption,Color.WHITE)
		for d in [-1,1]:
			var p := Vector2(136+d*100,36)
			draw_polyline([p+Vector2(-d*6,-8),p+Vector2(d*2,0),p+Vector2(-d*6,8)],AIM_COLOR,3,true)


func _stick(right: bool, color: Color, title: String) -> void:
	var center := _center(right)
	draw_circle(center,RADIUS,DARK,true,-1,true)
	draw_circle(center,RADIUS,Color(color,0.74),false,2,true)
	for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
		var point: Vector2 = center+d*48
		var side_tick: Vector2 = d.orthogonal()*6
		draw_polyline([point+side_tick,point+d*5,point-side_tick],color,2.4,true)
	var knob := center + (_aim if right else _walk) * 0.65
	draw_circle(knob,24,Color(color,0.82),true,-1,true)
	draw_circle(knob,24,Color("#fffce2"),false,2,true)
	if right:
		draw_circle(knob,10,DARK,false,2.5,true)
		draw_circle(knob,3,DARK)
		for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(knob+d*8,knob+d*15,DARK,2,true)
	_label(center+Vector2(0,RADIUS+15),title,color)
