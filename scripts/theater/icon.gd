@tool
extends Control
## 植物剧场的场记板，菜单缩略图与编辑器共用 64 × 64 设计坐标。
const INK := Color("#112931")
const MINT := Color("#78e1b3")
const CREAM := Color("#fff1c8")


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 64.0
	if scale_factor <= 0:
		return
	var origin := (size - Vector2.ONE * 64 * scale_factor) / 2
	var unit := Vector2.ONE * scale_factor
	draw_set_transform(origin, 0, unit)
	_panel(Rect2(5, 27, 55, 36), 6, Color("#0b181e57"))
	_panel(Rect2(4, 24, 56, 37), 5, INK)
	_panel(Rect2(7, 28, 50, 30), 3, MINT)
	_panel(Rect2(9, 33, 46, 23), 2, Color("#1c4046"))
	draw_rect(Rect2(7, 25, 50, 8), INK)
	_stripes(26, true)
	draw_set_transform(origin + Vector2(4, 15) * scale_factor, -0.24, unit)
	_panel(Rect2(-0.6, -0.6, 57.2, 13.2), 3, Color("#4ca58d"))
	_panel(Rect2(0.6, 0.6, 54.8, 10.8), 2, INK)
	_stripes(2, false)
	draw_set_transform(origin, 0, unit)
	draw_circle(Vector2(10, 21), 5.5, INK, true, -1, true)
	draw_circle(Vector2(10, 21), 2.8, Color("#ffcb72"), true, -1, true)

	# 两片叶子在小尺寸下用不同的亮度区分。
	draw_line(Vector2(31, 53), Vector2(33, 45), MINT, 3, true)
	_leaf(Vector2(31, 48), Vector2(15, 38), CREAM)
	_leaf(Vector2(32, 47), Vector2(48, 35), MINT)


func _panel(rect: Rect2, radius: int, color: Color) -> void:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.bg_color = color
	draw_style_box(style, rect)


func _stripes(y: float, reverse: bool) -> void:
	for i in range(3):
		var x := 6.0 + 16.0 * i
		var a := Vector2(x + (4 if reverse else 6), y)
		var b := a + Vector2(6 if reverse else -6, 7)
		var w := Vector2(9, 0)
		draw_colored_polygon(PackedVector2Array([a, a + w, b + w, b]), CREAM)
		draw_line(a, b, CREAM, 0.7, true)
		draw_line(a + w, b + w, CREAM, 0.7, true)


func _leaf(base: Vector2, tip: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	var middle := base.lerp(tip, 0.5)
	var side := (tip - base).orthogonal() * 0.29
	for i in range(20):
		var angle := TAU * i / 20.0
		points.append(middle + (tip - middle) * cos(angle) + side * sin(angle) * absf(sin(angle)))
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, color, 0.8, true)
