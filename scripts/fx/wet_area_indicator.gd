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

## 画面偏移（px，负 = 上）。**只挪这条线，挂水判定仍然以落点（僵尸脚底）为中心**，
## 所以框和真实覆盖范围会差这 30px —— 调参时按「框的位置 - 30」去理解。
@export var display_offset: Vector2 = Vector2(0.0, -30.0)

## 上下两条边各自再往上挪多少 px（正数 = 上移）。
## (上边, 下边) —— 微调框时常只需要动一条边，所以拆成两个数。
## ⚠️ 同样**只影响画面**，不参与挂水判定。
@export var edge_shift_up: Vector2 = Vector2(9.0, 7.0)

## 左右两条边各往外扩多少 px（正数 = 往外）。同理只影响画面。
@export var edge_expand_x: float = 13.0

## 多少秒后自动消失。0 = 一直留着（会越堆越多，只适合单发调试）
## 5.3 = 大招漩涡的完整时长（birth 0.14 + life 4.51 + fade 0.35 = 5.0）再留 0.3 余量，
## 保证框一定比漩涡后消失。改漩涡时长的话这里要跟着改。
@export var auto_free_time: float = 5.3


func _ready() -> void:
	## 跟着场上最上层之上画，但别盖住 UI
	z_as_relative = false
	z_index = 3999
	if auto_free_time > 0.0:
		## 🔴 第二个参数 process_always **必须传 false**（默认是 true）。
		##    true = 暂停照走 → 按空格后 5.3 秒一到框就没了，
		##    而漩涡的 _process 被暂停停住、画面里还在，于是「框比漩涡先消失」。
		##    false = 跟着 SceneTree.paused 一起停，暂停多久框就等多久，始终和漩涡同步。
		var t: SceneTreeTimer = get_tree().create_timer(auto_free_time, false)
		t.timeout.connect(queue_free)
	queue_redraw()


func _draw() -> void:
	var half: Vector2 = area_size * 0.5
	## 上下边各自独立偏移，所以矩形不再是对称的 Rect2(-half, area_size)
	var top_y: float = -half.y + display_offset.y - edge_shift_up.x
	var bottom_y: float = half.y + display_offset.y - edge_shift_up.y
	## 左右各往外扩 edge_expand_x
	var left_x: float = -half.x + display_offset.x - edge_expand_x
	var width: float = area_size.x + edge_expand_x * 2.0
	var rect := Rect2(
		Vector2(left_x, top_y),
		Vector2(width, bottom_y - top_y)
	)
	draw_rect(rect, line_color, false, line_width)
