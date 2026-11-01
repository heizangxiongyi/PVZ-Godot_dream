extends Node2D
class_name WetAreaIndicator

## 大招挂水范围的**调试用**矩形框（只画线，不参与任何判定）
##
## 挂水判定本身写在 `bullet_020_lotus_orb.gd::_wet_3x3()` 里，用的是
## 「僵尸节点原点（= 脚底）是否落在以落点为中心的矩形内」。
## 这个节点只负责把那个矩形画出来，方便肉眼核对覆盖到哪几只。
##
## 关掉：把 `bullet_020_lotus_orb.gd` 的 `show_wet_area_debug` 置 false 即可，
## 判定逻辑一行都不受影响。

## 矩形尺寸（px）。默认 = 3 格 × 3 行：格子 76×95（scenes/ui/plant_cell.tscn）
@export var area_size: Vector2 = Vector2(228.0, 285.0)

## 线色。默认是亮蓝，透一点免得盖住僵尸
@export var line_color: Color = Color(0.25, 0.68, 1.0, 0.9)
@export var line_width: float = 2.0

## 多少秒后自动消失。0 = 一直留着（会越堆越多，只适合单发调试）
@export var auto_free_time: float = 4.0


func _ready() -> void:
	## 跟着场上最上层之上画，但别盖住 UI
	z_as_relative = false
	z_index = 3999
	if auto_free_time > 0.0:
		var t: SceneTreeTimer = get_tree().create_timer(auto_free_time)
		t.timeout.connect(queue_free)
	queue_redraw()


func _draw() -> void:
	var half: Vector2 = area_size * 0.5
	draw_rect(Rect2(-half, area_size), line_color, false, line_width)
