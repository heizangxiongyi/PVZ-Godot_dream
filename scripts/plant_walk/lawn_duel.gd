@tool
extends Node2D

const LIGHT := preload("res://scenes/plant_walk/day_grass_light.png")
const DARK := preload("res://scenes/plant_walk/day_grass_dark.png")
const MENU := "res://scenes/main/03MiniGameChooesLevel.tscn"
const COLS := 12
const ROWS := 7
const TILE := 80
const BOARD := Vector2(COLS * TILE, ROWS * TILE)
const PAVING := preload("res://assets/image/background/background1.jpg")
const BORDER := 48.0
# 前院右侧路沿的砖缝端点，分别位于草坪侧和道路侧，避开原图中的草叶和马路。
const INNER := [Vector2(988, 154), Vector2(994, 201), Vector2(999, 259),
	Vector2(1015, 323), Vector2(1004, 412), Vector2(1003, 501), Vector2(1004, 576)]
const OUTER := [Vector2(1038, 151), Vector2(1048, 193), Vector2(1062, 258),
	Vector2(1073, 321), Vector2(1087, 411), Vector2(1096, 499), Vector2(1103, 577)]
const GRID := Color(0.79, 0.93, 1.0, 0.6)


func _ready() -> void:
	$Pool.item_rect_changed.connect(queue_redraw)
	$Grid.draw.connect(_draw_grid)
	$PlantBars.draw.connect(_draw_plant_bars)
	$PlantBars.queue_redraw()
	$Grid.queue_redraw()
	if Engine.is_editor_hint():
		return
	get_viewport().size_changed.connect(_fit_board)
	_fit_board()


func _fit_board() -> void:
	var viewport := get_viewport_rect().size
	# 给完整石砖外框、顶部按钮和底部留白预留空间。
	var available := viewport - Vector2(32, 72)
	var extent := BOARD + Vector2.ONE * BORDER * 2.0
	var cell := maxf(1.0, floorf(TILE * minf(available.x / extent.x, available.y / extent.y)))
	var camera: Camera2D = $Camera2D
	camera.zoom = Vector2.ONE * cell / TILE
	camera.position = BOARD * 0.5 - Vector2(0, 23) / camera.zoom
	$Grid.queue_redraw()


# 每块砖用四个纹理坐标消除原图透视，按边长调整砖数，四角单独拼接。
func _paver(origin: Vector2, along: Vector2, outward: Vector2, index: int) -> void:
	var points := PackedVector2Array([origin, origin + along, origin + along + outward, origin + outward])
	var uv := PackedVector2Array([INNER[index], INNER[index + 1], OUTER[index + 1], OUTER[index]])
	for i in uv.size():
		uv[i] /= PAVING.get_size()
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, PAVING)


func _pave_edge(start: Vector2, edge: Vector2, normal: Vector2) -> void:
	var count := maxi(1, roundi(edge.length() / 60.0))
	var step := edge / count
	for i in count:
		var index := mini(i, count - 1 - i) % (INNER.size() - 1)
		if i * 2 >= count:
			_paver(start + (i + 1) * step, -step, normal * BORDER, index)
		else:
			_paver(start + i * step, step, normal * BORDER, index)


func _draw_border() -> void:
	var outer := Rect2(Vector2.ZERO, BOARD).grow(BORDER)
	draw_rect(outer.grow(2), Color("#705a48"))
	_pave_edge(Vector2.ZERO, Vector2.RIGHT * BOARD.x, Vector2.UP)
	_pave_edge(Vector2.DOWN * BOARD.y, Vector2.RIGHT * BOARD.x, Vector2.DOWN)
	_pave_edge(Vector2.ZERO, Vector2.DOWN * BOARD.y, Vector2.LEFT)
	_pave_edge(Vector2.RIGHT * BOARD.x, Vector2.DOWN * BOARD.y, Vector2.RIGHT)
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := Vector2(BOARD.x if x > 0 else 0.0, BOARD.y if y > 0 else 0.0)
			var dx := Vector2(x * BORDER, 0)
			var dy := Vector2(0, y * BORDER)
			_paver(corner, dx, dy, 1)
			draw_line(corner, corner + dx, Color("#977d60"), 1.5, true)
			draw_line(corner, corner + dy, Color("#977d60"), 1.5, true)
	draw_rect(outer, Color("#b29872"), false, 2.0, true)


func _draw() -> void:
	_draw_border()
	# 水池旋转过，按棋盘坐标跳过完整覆盖的格子，留出浮点误差。
	var pool: Control = $Pool
	var pool_bounds := (pool.get_transform() * Rect2(Vector2.ZERO, pool.size)).grow(0.01)
	# 与草坪探路的贴图裁切和叠放顺序一致，深色草皮的中心下移 3 像素。
	var ratio := Vector2(TILE, TILE) / Vector2(126, 129)
	for row in ROWS:
		for col in range(COLS - 1, -1, -1):
			if pool_bounds.encloses(Rect2(Vector2(col, row) * TILE, Vector2(TILE, TILE))):
				continue
			var dark := (row + col) % 2 == 1
			var tile := DARK if dark else LIGHT
			var origin := Vector2(col, row) * TILE - Vector2(16, 21 if dark else 18) * ratio
			draw_texture_rect(tile, Rect2(origin, tile.get_size() * ratio), false)


func _draw_grid() -> void:
	var width: float = 1.0 / $Camera2D.zoom.x
	for col in COLS + 1:
		var x := col * TILE
		$Grid.draw_line(Vector2(x, 0), Vector2(x, BOARD.y), GRID, width, true)
	for row in ROWS + 1:
		var y := row * TILE
		$Grid.draw_line(Vector2(0, y), Vector2(BOARD.x, y), GRID, width, true)


# 仅用于阵型展示。以格子为基准，避免右岸镜像或植物缩放影响条形尺寸。
func _draw_plant_bars() -> void:
	var bars: Node2D = $PlantBars
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color(0.035, 0.09, 0.15, 0.92)
	outline.set_corner_radius_all(3)
	var ally := StyleBoxFlat.new()
	ally.set_corner_radius_all(2)
	ally.bg_color = Color(0.34, 0.9, 0.24)
	var enemy := ally.duplicate() as StyleBoxFlat
	enemy.bg_color = Color("#f73b5c")
	for plant: Node2D in $WallNuts.get_children() + $SidePlants.get_children():
		var cell := (to_local(plant.global_position) / TILE).floor()
		var center := cell * TILE + Vector2(TILE * 0.5, 0)
		var rect := Rect2(center + Vector2(-24, 0), Vector2(48, 4))
		bars.draw_style_box(outline, rect.grow(1.25))
		bars.draw_style_box(enemy if center.x > BOARD.x * 0.5 else ally, rect)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var point := get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouseButton).position
	var cell := (point / TILE).floor()
	for plant: Node2D in $WallNuts.get_children() + $SidePlants.get_children():
		if plant.is_visible_in_tree() and (to_local(plant.global_position) / TILE).floor() == cell:
			$SelectionFrame.select_cell(cell * TILE, TILE, cell.x >= COLS * 0.5)
			get_viewport().set_input_as_handled()
			return
	$SelectionFrame.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MENU)
