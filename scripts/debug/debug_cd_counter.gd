extends Node2D
## 【临时调试】在植物头顶显示「距离下一发攻击还剩几秒」的倒计时
## 挂在植物本体身上：拿起（remove_child）时跟着本体走、读数定格，
## 放下（add_child）后恢复更新，正好用来观察冷却快照的接回。
## 用完删掉本文件 + 植物 _ready 里的挂载行即可。

var label: Label
var _plant: Plant000Base
var _comp: AttackComponentBase


## 挂到植物身上（在植物 _ready 里这样调）：
##   var dbg = load("res://scripts/debug/debug_cd_counter.gd").new()
##   dbg.attach(self)
func attach(plant: Plant000Base) -> void:
	_plant = plant
	## 把自己挂到植物身上（跟着本体走：拿起/放下都带着）
	plant.add_child(self)
	## 压到最上层（用绝对 z 避免被行容器叠加）
	z_as_relative = false
	z_index = 4095
	## 头顶上方：根节点原点是底边中点，头顶约 -107，往上再抬一点
	position = Vector2(0, -135)

	label = Label.new()
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(-60, 0)
	label.size = Vector2(120, 30)
	add_child(label)


func _process(_delta: float) -> void:
	if _comp == null:
		if not is_instance_valid(_plant):
			return
		_comp = _plant.get_node_or_null("AttackComponent") as AttackComponentBase
		if _comp == null:
			label.text = "无组件"
			return
	var t := _comp.get_cd_timer()
	if t == null:
		label.text = "无计时器"
		return
	if t.is_stopped():
		label.text = "已停"
	elif t.paused:
		label.text = "%.1fs(冻)" % t.time_left
	else:
		label.text = "%.1fs" % t.time_left
