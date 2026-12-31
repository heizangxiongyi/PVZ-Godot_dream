extends Node2D

const WalkTouch := preload("res://scripts/plant_walk/walk_touch.gd")
var touch_pad: WalkTouch

const Ground := preload("res://scripts/plant_walk/garden_ground.gd")
const Walls := preload("res://scripts/plant_walk/garden_walls.gd")
const Toolbar := preload("res://scripts/plant_walk/lab_toolbar.gd")
const TILE := Ground.TILE
const STEP := 0.425
const MENU := "res://scenes/main/03MiniGameChooesLevel.tscn"
const LEAVES := [
	preload("res://assets/image/Weather Station/SelectorScreen_Leaf1.png"),
	preload("res://assets/image/Weather Station/SelectorScreen_Leaf3.png"),
	preload("res://assets/image/Weather Station/SelectorScreen_Leaf4.png"),
	preload("res://assets/image/Weather Station/SelectorScreen_Leaf5.png")
]
const FLOWER := preload("res://assets/image/Weather Station/SelectorScreen_Flower1.png")
@onready var ground: Ground = $Ground
@onready var walls: Walls = $Walls
@onready var pot: Node2D = $FlowerPot
@onready var camera: Camera2D = $Camera2D
@onready var guides: Node2D = $Guides
@onready var hud: Toolbar = $HUD
var original: PackedStringArray
var past: Array[Dictionary] = []
var future: Array[Dictionary] = []
var erasing := false
var floor_visible := false
var cell: Vector2i
var hover := Vector2i(-1,-1)
var grid := false
var editing := false
var drawing := false
var stroke_started := false
var walk_grid := false
var panning := false
var overview := true
var headroom := 0.0
var walk: Tween
var extent: Vector2
var last_paint: Vector2i


func _ready() -> void:
	SoundManager.stop_bgm()
	original = ground.rows.duplicate()
	extent = Vector2(ground.dimensions() * TILE)
	cell = ground.dimensions() / 2
	pot.position = _foot()
	walls.setup(ground.dimensions())
	hud.wall_icon(walls.atlas.get_texture(),Walls.Masonry.region(0))
	walls.follow(pot,0)
	guides.z_index = 210
	guides.draw.connect(_draw_guides)
	hud.toggle_grid.connect(_toggle_grid)
	hud.toggle_brush.connect(_change_mode)
	hud.fit.connect(_fit)
	hud.leave.connect(_leave)
	hud.undo.connect(_history.bind(false))
	hud.reset.connect(_restore)
	get_viewport().size_changed.connect(_fit)
	get_window().focus_exited.connect(_release)
	if WalkTouch.wanted():
		touch_pad = WalkTouch.new()
		hud.add_child(touch_pad)
		hud.hint.text = "拖动左下摇杆移动    点「试铺」编辑地形"
	_fit()


func _draw() -> void:
	var board := Rect2(Vector2.ZERO, extent)
	draw_rect(board.grow(32), Color("#071811"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 721
	for edge in 4:
		var start := [Vector2.ZERO,Vector2(extent.x,0),extent,Vector2(0,extent.y)][edge] as Vector2
		var length := extent[edge % 2]
		for i in range(0, int(length), 22):
			draw_set_transform(start, edge * PI / 2)
			var leaf: Texture2D = LEAVES[rng.randi_range(0,3)]
			var h := rng.randf_range(54,94)
			draw_texture_rect(leaf, Rect2(i-26,-h+4,62,h),false,Color("#98b891"))
			if rng.randf() < 0.09:
				draw_texture_rect(FLOWER,Rect2(i-13,-53,26,30),false)
	draw_set_transform(Vector2.ZERO)
	draw_rect(board.grow(19), Color("#3b2419"))
	draw_rect(board.grow(13), Color("#b2743e"), false, 10)
	draw_rect(board.grow(9), Color("#ffe29c"), false, 3)


func _draw_guides() -> void:
	var pixel := 1.0 / camera.zoom.x
	if grid:
		var tint := Color(0.9,1.0,1.0,0.42)
		for x in ground.dimensions().x+1:
			guides.draw_line(Vector2(x*TILE,0), Vector2(x*TILE,extent.y),tint,pixel)
		for y in ground.dimensions().y+1:
			guides.draw_line(Vector2(0,y*TILE), Vector2(extent.x,y*TILE),tint,pixel)
	if editing:
		var marker := Vector2(cell * TILE) + Vector2.ONE * TILE * 0.5
		guides.draw_circle(marker,11,Color("#20341e"))
		guides.draw_circle(marker,8,Color("#c7f664"))
		guides.draw_arc(marker,15,0,TAU,32,Color("#ffffbb"),pixel*1.5,true)
	if ground.at(hover) != "" and editing:
		var r := Rect2(hover*TILE,Vector2.ONE*TILE)
		var outline := Color("#ffed94")
		if hud.brush == Toolbar.WALL:
			outline = Color("#f57b5e") if hover == cell or erasing else Color("#fbdb80")
		guides.draw_rect(r,Color(outline,0.16))
		guides.draw_rect(r.grow(-pixel*2),Color("#332212cc"),false,4*pixel)
		guides.draw_rect(r.grow(-pixel*2),outline,false,2*pixel)


func _foot() -> Vector2:
	return (Vector2(cell)+Vector2(0.5,0.775)) * TILE


func _can_step(from: Vector2i, dir: Vector2i) -> bool:
	var next := from + dir
	if ground.at(next).is_empty() or walls.has_wall(next):
		return false
	if dir.x != 0 and dir.y != 0:
		# 任意一侧被堵住时，花盆都不能从墙角斜穿过去。
		return not (walls.has_wall(from + Vector2i(dir.x,0)) or walls.has_wall(from + Vector2i(0,dir.y)))
	return true


func _step(dir: Vector2i) -> void:
	if not _can_step(cell,dir):
		return
	var next := cell+dir
	var surface := ground.at(next)
	cell = next
	var seconds: float = STEP * Vector2(dir).length() / Ground.TYPES[surface][4]
	walk = create_tween().set_parallel()
	walk.tween_property(pot,"position",_foot(),seconds)
	if dir.x != 0:
		var body: Node2D = $FlowerPot/PeaShooter/Body
		if signf(body.transform.determinant()) != dir.x:
			var pose := body.transform
			pose.x = -pose.x
			body.transform = pose
		for wheel in [$FlowerPot/LeftWheel/Face,$FlowerPot/RightWheel/Face]:
			walk.tween_property(wheel,"rotation_degrees",90.0*dir.x,seconds).as_relative()


func _drive_player() -> void:
	if not editing and not panning and (not walk or not walk.is_running()):
		var dir := Vector2i(
			int(_held(KEY_D,KEY_RIGHT))-int(_held(KEY_A,KEY_LEFT)),
			int(_held(KEY_S,KEY_DOWN))-int(_held(KEY_W,KEY_UP)))
		if touch_pad and touch_pad.direction()!=Vector2i.ZERO:
			dir = touch_pad.direction()
		if dir != Vector2i.ZERO:
			_step(dir)
	if not editing and not overview and not panning and walk and walk.is_running():
		camera.position = pot.position - Vector2(0,22)
		_clamp_camera()


func _process(delta: float) -> void:
	_drive_player()
	if not editing:
		walls.follow(pot,delta)
	var show_floor := editing and hud.brush != Toolbar.WALL
	if floor_visible != show_floor:
		floor_visible = show_floor
		walls.show_floor(show_floor)
		guides.queue_redraw()
	if overview and not editing and headroom == 0.0 and cell.y == 0:
		_fit()
	var point := _point()
	if point != hover:
		hover = point
		guides.queue_redraw()
	walls.preview(hover,editing and not show_floor and hover != cell and not erasing and not panning)
	var here := hover if editing and ground.at(hover) != "" else cell
	hud.describe(ground.at(here), here, editing, grid, walls.has_wall(here), here == cell)


func _held(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_key_pressed(arrow)


func _point(screen := get_viewport().get_mouse_position()) -> Vector2i:
	if screen.y < 50 or screen.y >= get_viewport_rect().size.y - (90 if editing else 38):
		return Vector2i(-1,-1)
	return Vector2i(((ground.get_global_transform_with_canvas().affine_inverse() * screen) / TILE).floor())


func _fit() -> void:
	overview = true
	var free := get_viewport_rect().size - Vector2(58,166 if editing else 114)
	# 玩法验证在全景中行走，给左边摇杆留出空间，避免遮住左下角地块。
	var gutter := 155.0 if touch_pad and not editing and touch_pad.mode==WalkTouch.Mode.WALK else 0.0
	free.x -= gutter
	# 第一行墙顶在地图外。编辑时提前留出这一格，放下首块墙时鼠标不会跳格。
	headroom = float(TILE) if editing or cell.y == 0 else 0.0
	for x in ground.dimensions().x:
		if walls.has_wall(Vector2i(x,0)):
			headroom = TILE
			break
	camera.zoom = Vector2.ONE * maxf(1.0,floorf(minf(free.x/extent.x,free.y/(extent.y+headroom))*TILE)) / TILE
	camera.position = (extent-Vector2(0,headroom))*0.5 + Vector2(-gutter*0.5,20 if editing else -6)/camera.zoom
	camera.force_update_scroll()
	guides.queue_redraw()


func _clamp_camera() -> void:
	var margin := get_viewport_rect().size * 0.5 / camera.zoom
	margin -= Vector2(60,110) / camera.zoom
	margin = margin.min(extent * 0.5)
	camera.position = camera.position.clamp(margin-Vector2(0,TILE),extent-margin)
	camera.force_update_scroll()


func _zoom(factor: float) -> void:
	var before := get_global_mouse_position()
	var zoom := camera.zoom.x * factor
	if zoom <= 0.47:
		_fit()
		return
	overview = false
	camera.zoom = Vector2.ONE * minf(zoom,2.8)
	camera.force_update_scroll()
	camera.position += before - get_global_mouse_position()
	_clamp_camera()
	guides.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index == (MOUSE_BUTTON_RIGHT if erasing else MOUSE_BUTTON_LEFT):
			drawing = false
			erasing = false
			guides.queue_redraw()
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			panning = false
	if event is InputEventMouseMotion:
		if panning:
			camera.position -= event.relative / camera.zoom
			_clamp_camera()
		elif drawing:
			_stroke(_point(event.position))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if editing:
					_change_mode()
				else:
					_leave()
			KEY_B:
				if not editing:
					_change_mode()
				_release()
				hud.choose(Toolbar.WALL)
			KEY_G: _toggle_grid()
			KEY_E: _change_mode()
			KEY_F: _fit()
			KEY_Z, KEY_Y:
				if event.ctrl_pressed and editing:
					_history(event.keycode == KEY_Y or event.shift_pressed)
	elif event is InputEventMouseButton and event.pressed:
		var point := _point(event.position)
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _zoom(1.2)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom(1.0/1.2)
			MOUSE_BUTTON_MIDDLE:
				drawing = false
				panning = true
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if not editing or panning or drawing or ground.at(point) == "":
					return
				var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
				if right and hud.brush != Toolbar.WALL:
					hud.choose(ground.at(point))
					return
				drawing = true
				erasing = right
				last_paint = point
				stroke_started = false
				guides.queue_redraw()
				_stroke(point)


func _stroke(point: Vector2i) -> void:
	if ground.at(point) == "":
		last_paint = Vector2i(-1,-1)
		return
	if ground.at(last_paint) == "":
		last_paint = point
	var previous := last_paint
	var diff := (point-last_paint).abs()
	var steps := maxi(1,maxi(diff.x,diff.y))
	for i in range(1,steps+1):
		var tile := Vector2i(Vector2(last_paint).lerp(Vector2(point),float(i)/steps).round())
		if hud.brush == Toolbar.WALL:
			# 斜向拖动时补一格转角，保证四邻接。
			if tile.x != previous.x and tile.y != previous.y:
				_paint(Vector2i(tile.x,previous.y))
		_paint(tile)
		previous = tile
	last_paint = point


func _paint(tile: Vector2i) -> void:
	if hud.brush == Toolbar.WALL:
		if tile == cell or walls.has_wall(tile) == (not erasing):
			return
	elif ground.at(tile) == hud.brush:
		return
	if not stroke_started:
		_remember()
		stroke_started = true
	if hud.brush == Toolbar.WALL:
		walls.set_wall(tile,not erasing)
	else:
		ground.paint(tile,hud.brush)


func _snapshot() -> Dictionary:
	return {"rows":ground.rows.duplicate(), "walls":walls.blocks.keys()}


func _apply(rows: PackedStringArray, cells: Array) -> void:
	ground.rows = rows.duplicate()
	walls.replace(cells)
	# 试走后再撤销，原来的位置可能落在新恢复的墙内。
	if walls.has_wall(cell):
		var nearest := ground.dimensions().length_squared() + 1
		var free := cell
		for y in ground.dimensions().y:
			for x in ground.dimensions().x:
				var p := Vector2i(x,y)
				if not walls.has_wall(p) and p.distance_squared_to(cell) < nearest:
					nearest = p.distance_squared_to(cell)
					free = p
		cell = free
		pot.position = _foot()
		guides.queue_redraw()


func _remember() -> void:
	past.push_back(_snapshot())
	if past.size() > 80:
		past.pop_front()
	future.clear()


func _history(redo: bool) -> void:
	drawing = false
	var source := future if redo else past
	var target := past if redo else future
	if not source.is_empty():
		target.push_back(_snapshot())
		var state: Dictionary = source.pop_back()
		_apply(state.rows,state.walls)


func _restore() -> void:
	_release()
	if ground.rows != original or walls.blocks.size() != walls.layout.size() or not walls.layout.all(walls.has_wall):
		_remember()
		_apply(original,walls.layout)


func _toggle_grid() -> void:
	grid = not grid
	guides.queue_redraw()


func _change_mode() -> void:
	_release()
	if not editing:
		if walk and walk.is_running():
			walk.kill()
			pot.position = _foot()
		walk_grid = grid
		grid = true
	else:
		grid = walk_grid
	editing = not editing
	pot.visible = not editing
	walls.show_floor(editing and hud.brush != Toolbar.WALL)
	walls.preview(cell,false)
	hud.mode(editing)
	if touch_pad:
		touch_pad.visible = not editing
		if not editing:
			hud.hint.text = "拖动左下摇杆移动    点「试铺」编辑地形"
	if overview:
		_fit()
	guides.queue_redraw()


func _release() -> void:
	if touch_pad:
		touch_pad.cancel()
	erasing = false
	drawing = false
	panning = false


func _leave() -> void:
	get_tree().change_scene_to_file(MENU)
