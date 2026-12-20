extends Node2D

const CORNER := Vector2(26, 20)
const THICKNESS := 7.5
const PERIOD := 0.95
const OUTLINE := Color(0.025, 0.045, 0.065)
const FILL := Color(0.97, 0.74, 0.24)
const SHADE := Color(0.60, 0.35, 0.09, 0.86)
const HIGHLIGHT := Color(1.0, 0.91, 0.58, 0.9)

var shadow := Node2D.new()
var shadow_material := ShaderMaterial.new()
var side := 80.0
var elapsed := 0.0
var inset := 1.5


func _ready() -> void:
	shadow_material.shader = preload("res://shaders/my_shader/selection_corner_shadow.gdshader")
	shadow_material.set_shader_parameter("corner_size", CORNER)
	shadow_material.set_shader_parameter("corner_thickness", THICKNESS)
	shadow.material = shadow_material
	shadow.show_behind_parent = true
	add_child(shadow)
	shadow.draw.connect(func(): shadow.draw_rect(Rect2(0, 0, side, side).grow(10), Color.WHITE))
	visibility_changed.connect(func(): set_process(visible))
	set_process(visible)


func select_cell(origin: Vector2, tile_size: float) -> void:
	position = origin
	side = tile_size
	elapsed = 0.0
	shadow_material.set_shader_parameter("tile_size", Vector2.ONE * side)
	shadow.queue_redraw()
	show()
	_process(0.0)


func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, PERIOD)
	inset = 1.5 - 3.0 * (1.0 - absf(2.0 * elapsed / PERIOD - 1.0))
	shadow_material.set_shader_parameter("corner_inset", inset)
	queue_redraw()


func _draw() -> void:
	var corner := PackedVector2Array([
		Vector2.ZERO, Vector2(CORNER.x, 0), Vector2(CORNER.x, THICKNESS),
		Vector2(THICKNESS, THICKNESS), Vector2(THICKNESS, CORNER.y), Vector2(0, CORNER.y)
	])
	var border := corner.duplicate()
	border.append(Vector2.ZERO)
	var inner := PackedVector2Array([Vector2(25, 6), Vector2(6, 6), Vector2(6, 19)])
	var shine := PackedVector2Array([Vector2(2, 17), Vector2(2, 2), Vector2(24, 2)])
	for signs in [Vector2.ONE, Vector2(-1, 1), Vector2(1, -1), -Vector2.ONE]:
		var origin: Vector2 = (Vector2.ONE - signs) * side * 0.5 + signs * inset
		draw_set_transform(origin, 0, signs)
		draw_colored_polygon(corner, FILL)
		draw_polyline(inner, SHADE, 1.9, true)
		draw_polyline(shine, HIGHLIGHT, 1.0, true)
		draw_polyline(border, OUTLINE, 1.0, true)
