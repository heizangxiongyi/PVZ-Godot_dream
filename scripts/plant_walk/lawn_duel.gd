@tool
extends Node2D

const LIGHT := preload("res://scenes/plant_walk/day_grass_light.png")
const DARK := preload("res://scenes/plant_walk/day_grass_dark.png")
const MENU := "res://scenes/main/03MiniGameChooesLevel.tscn"
const COLS := 12
const ROWS := 7
const TILE := 80
const BOARD := Vector2(COLS * TILE, ROWS * TILE)
const GRID := Color(0.79, 0.93, 1.0, 0.6)


func _ready() -> void:
	$Grid.draw.connect(_draw_grid)
	$Grid.queue_redraw()
	if Engine.is_editor_hint():
		return
	get_viewport().size_changed.connect(_fit_board)
	_fit_board()


func _fit_board() -> void:
	var viewport := get_viewport_rect().size
	# 上方留出返回按钮和草皮边缘，缩放后每格占整数像素。
	var cell := maxf(1.0, floorf(minf((viewport.x - 40) / COLS, (viewport.y - 84) / ROWS)))
	var camera: Camera2D = $Camera2D
	camera.zoom = Vector2.ONE * cell / TILE
	camera.position = BOARD * 0.5 - Vector2(0, 22) / camera.zoom
	$Grid.queue_redraw()


func _draw() -> void:
	# 与草坪探路的贴图裁切和叠放顺序一致，深色草皮的中心下移 3 像素。
	var ratio := Vector2(TILE, TILE) / Vector2(126, 129)
	for row in ROWS:
		for col in range(COLS - 1, -1, -1):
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


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MENU)
