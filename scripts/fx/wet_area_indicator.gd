extends Node2D
class_name WetAreaIndicator

## 大招挂水/漩涡范围的矩形框：**判定的可视化，框到哪判定就到哪**
##
## 判定本身分别写在 `bullet_020_lotus_orb.gd::_wet_around()`（落地挂水）和
## `lotus_vortex.gd::_in_tick_area()`（跳伤 / 减速 / 牵引），三处共用
## `wet_area_size` + `wet_area_offset` 这一套数据，本节点只负责把那个 rect 画出来。
##
## 🔴 2026-11-02 之前这里有一组 `display_offset / edge_shift_up / edge_expand_x`
##    纯画面偏移 —— 当时为了让框「对齐动画」反复调过三次，判定却一直是 228×285 没动，
##    于是框看起来比真实范围大一圈，玩家走进框里不会被拉。现在那三个参数**已删除**，
##    框只画 `area_size`，判定也只认 `area_size`，两边不可能再对不上。
##
## 关掉：把 `bullet_020_lotus_orb.gd` 的 `show_wet_area_debug` 置 false 即可。

## 矩形尺寸（px）。**这就是真实判定范围本身**，不是"画个框参考一下"：
## 落点挂水、漩涡每次跳伤、减速、牵引，用的都是同一个 rect。
##
## 294 × 287 的来源：最早是「3 格 × 3 行」= 228 × 285（格子 76×95），
## 后来按手感左右各放宽 33px → 294 宽。
## ⚠️ 这里**只有尺寸和位置两样东西**，故意不留任何"只挪画面"的微调参数 ——
##    以前那组 display_offset / edge_shift_up / edge_expand_x 就是靠"只挪画面"
##    把框画得比判定大一圈，害得玩家走进框不被拉。想挪框请改子弹的 `wet_area_offset`。
@export var area_size: Vector2 = Vector2(294.0, 287.0)

## 线色。默认是亮蓝，透一点免得盖住僵尸
@export var line_color: Color = Color(0.25, 0.68, 1.0, 0.9)
@export var line_width: float = 2.0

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
	draw_rect(Rect2(-half, area_size), line_color, false, line_width)