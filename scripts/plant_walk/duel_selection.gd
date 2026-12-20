extends Node2D

const CORNER := Vector2(26, 20)
const THICKNESS := 7.5
const PERIOD := 0.95
const OUTLINE := Color(0.025, 0.045, 0.065)
const GOLD := Color("#ffae26")
const PURPLE := Color("#b472ff")

var fill := GOLD
var shade := Color("#aa530cd9")
var highlight := Color("#ffe69ae6")
var lower_corners := Node2D.new()
var shadow_material := ShaderMaterial.new()
var side := 80.0
var elapsed := 0.0
var inset := 1.5


func _ready() -> void:
	shadow_material.shader = preload("res://shaders/my_shader/selection_corner_shadow.gdshader")
	shadow_material.set_shader_parameter("corner_size", CORNER)
	shadow_material.set_shader_parameter("corner_thickness", THICKNESS)
	# 上角由排在植物前面的 SelectionFrame 绘制，下角单独覆盖植物。
	lower_corners.name = "LowerCorners"
	lower_corners.z_index = 10
	add_child(lower_corners)
	lower_corners.draw.connect(_draw_pair.bind(lower_corners, -1.0))
	for layer: Node2D in [self, lower_corners]:
		var shadow := Node2D.new()
		shadow.name = "SoftShadow"
		shadow.material = shadow_material
		shadow.show_behind_parent = true
		layer.add_child(shadow)
		shadow.draw.connect(_draw_shadow.bind(shadow, layer == lower_corners))
	visibility_changed.connect(func(): set_process(visible))
	set_process(visible)


func select_cell(origin: Vector2, tile_size: float, enemy: bool) -> void:
	fill = PURPLE if enemy else GOLD
	shade = Color("#6426a8d9") if enemy else Color("#aa530cd9")
	highlight = Color("#edd5ffe6") if enemy else Color("#ffe69ae6")
	position = origin
	side = tile_size
	elapsed = 0.0
	shadow_material.set_shader_parameter("tile_size", Vector2.ONE * side)
	$SoftShadow.queue_redraw()
	lower_corners.get_node('SoftShadow').queue_redraw()
	show()
	_process(0.0)


func _process(delta: float) -> void:
	elapsed = fmod(elapsed + delta, PERIOD)
	inset = 1.5 - 3.0 * (1.0 - absf(2.0 * elapsed / PERIOD - 1.0))
	shadow_material.set_shader_parameter("corner_inset", inset)
	queue_redraw()
	lower_corners.queue_redraw()


func _draw_shadow(canvas: Node2D, bottom: bool) -> void:
	var bounds := Rect2(0, 0, side, side).grow(10)
	bounds.size.y *= 0.5
	if bottom:
		bounds.position.y += bounds.size.y
	canvas.draw_rect(bounds, Color.WHITE)


func _draw() -> void:
	_draw_pair(self, 1.0)


func _draw_pair(canvas: Node2D, vertical: float) -> void:
	var corner := PackedVector2Array([
		Vector2.ZERO, Vector2(CORNER.x, 0), Vector2(CORNER.x, THICKNESS),
		Vector2(THICKNESS, THICKNESS), Vector2(THICKNESS, CORNER.y), Vector2(0, CORNER.y)
	])
	var border := corner.duplicate()
	border.append(Vector2.ZERO)
	var inner := PackedVector2Array([Vector2(25, 6), Vector2(6, 6), Vector2(6, 19)])
	var shine := PackedVector2Array([Vector2(2, 17), Vector2(2, 2), Vector2(24, 2)])
	for signs in [Vector2(1, vertical), Vector2(-1, vertical)]:
		var origin: Vector2 = (Vector2.ONE - signs) * side * 0.5 + signs * inset
		canvas.draw_set_transform(origin, 0, signs)
		canvas.draw_colored_polygon(corner, fill)
		canvas.draw_polyline(inner, shade, 1.9, true)
		canvas.draw_polyline(shine, highlight, 1.0, true)
		canvas.draw_polyline(border, OUTLINE, 1.0, true)
