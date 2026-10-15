extends Node2D

## 叶绿素藤蔓环（常驻装饰）的「亮度保护」
##
## 背景：藤蔓环挂在植物节点下，而植物的 modulate 在施肥大招时会被
## plant_000_base.gd:327 设成 Color(1.5, 1.5, 1.5, 1)，结束时恢复 Color(1, 1, 1, 1)。
## Godot 的 modulate 是**向下相乘给所有子节点**的，所以环会被植物一起提亮 —— 这不合预期。
##
## 做法：把父级植物带来的倍率除掉，让环的最终亮度恒定 = 场景里设定的 modulate。
## → 想改环的亮度，改场景里 VineRing 的 modulate（编辑器里直接调），不要改这个脚本。
##
## 为什么用「每帧比对」而不是信号：植物没有大招开始/结束的信号，且 modulate 可能被
## 别处改动。这里只在父级倍率真的变化时才重新赋值，稳定时每帧只做一次浮点比较。

## 基准亮度：_ready 时从场景设定的 modulate 读入，作为唯一真相来源
var _base_modulate: Color = Color.WHITE
## 上一次见到的父级 modulate，没变就跳过赋值
var _last_parent_modulate: Color = Color(-1, -1, -1, -1)

func _ready() -> void:
	_base_modulate = modulate

func _process(_delta: float) -> void:
	var parent_item := get_parent() as CanvasItem
	if parent_item == null:
		return
	var pm: Color = parent_item.modulate
	if pm.is_equal_approx(_last_parent_modulate):
		return
	_last_parent_modulate = pm
	## 逐通道相除，抵消父级（植物）带来的提亮；0 会导致除零，给个极小值兜底
	modulate = Color(
		_base_modulate.r / maxf(pm.r, 0.0001),
		_base_modulate.g / maxf(pm.g, 0.0001),
		_base_modulate.b / maxf(pm.b, 0.0001),
		_base_modulate.a / maxf(pm.a, 0.0001),
	)
