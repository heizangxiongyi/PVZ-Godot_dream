extends Node2D
class_name ElectricDetonateBoxDebug

## 临时调试：用蓝色线条画出电火点爆的伤害矩形框
@export var half_extent := 130.0
@export var lifetime := 1.0

func _ready() -> void:
	queue_redraw()
	var tween := create_tween()
	tween.tween_interval(lifetime)
	tween.tween_callback(queue_free)

func _draw() -> void:
	var rect := Rect2(Vector2(-half_extent, -half_extent), Vector2(half_extent * 2.0, half_extent * 2.0))
	draw_rect(rect, Color(0.3, 0.6, 1.0), false, 2.0)
