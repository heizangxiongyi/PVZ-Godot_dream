@tool
extends Control

# 水池顺时针旋转了 90°，局部上半部就是棋盘右半池。
# 两侧共用镜像池沿，材质在内缘渐隐，露出下方连续的动态水面。
func _ready() -> void:
	resized.connect(_resize_pool)
	_resize_pool()


func _resize_pool() -> void:
	$Half.size = Vector2i(ceili(size.x), ceili(size.y * 0.5)).maxi(2)
	$Half/Rim.size = size
	queue_redraw()


func _draw() -> void:
	var surface: Texture2D = $Half.get_texture()
	var half_size := Vector2(size.x, size.y * 0.5)
	draw_texture_rect(surface, Rect2(Vector2.ZERO, half_size), false)
	draw_set_transform(Vector2(0, size.y), 0.0, Vector2(1, -1))
	draw_texture_rect(surface, Rect2(Vector2.ZERO, half_size), false)
