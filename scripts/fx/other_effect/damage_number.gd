extends Node2D
class_name DamageNumber
## 伤害数字飘字：在受击位置弹出一个数字，向上飘并淡出。
## 由 Global.spawn_damage_number() 创建，挂在 CanvasLayerEffect 下（屏幕坐标）。

## 向上飘的距离（像素）
const RISE_DISTANCE := 54.0
## 上飘时长：CUBIC 缓出，后半程已经几乎不动，所以这个值就是「飘到顶」的时刻
const RISE_TIME := 0.5
## 弹出（缩放）时长
const POP_TIME := 0.12
## 飘到顶后到开始淡出的停顿。原来 0.35 太长，数字会在头顶挂一会儿挡住东西
const FADE_DELAY := 0.14
## 淡出时长
const FADE_TIME := 0.22
## 弹出手感：起始缩放与过冲缩放
const SCALE_START := 0.55
const SCALE_OVERSHOOT := 1.12

@onready var label: Label = $Label

## [param value] 伤害数值
## [param screen_pos] 屏幕坐标（调用方已用 canvas_transform 转换过）
## [param element] 伤害元素，决定文字配色（Global.E_DamageElement）
func setup(value: int, screen_pos: Vector2, element: int = Global.E_DamageElement.Normal) -> void:
	label.text = str(value)
	_apply_element_color(element)
	## 横向不抖：同一个受击点的数字一律对齐在僵尸中轴上，位置稳定可预期。
	## 同时出现多个数字由 Global 的 stack 机制统一往下错开（0.3s 内同点 +1 层，每层 40px），
	## 所以不需要靠随机抖动来避让——抖动只会让字忽左忽右，反而看起来"有时偏右有时刚好"。
	## 纵向保留 ±4 的轻微抖动，让连续单体伤害的数字不会像印刷体一样死板。
	position = screen_pos + Vector2(0.0, randf_range(-4.0, 4.0))
	## 暂停时数字跟着冻住（CanvasLayerEffect 本身不是 ALWAYS，这里显式声明更稳）
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_play()


## 按伤害元素换字色：主色取自元素色板，描边取同色系压暗（比统一深棕更贴合彩色字）
func _apply_element_color(element: int) -> void:
	var fill := Color(1.0, 0.980392, 0.858824)          # 默认米白
	var outline := Color(0.129412, 0.0588235, 0.0313726) # 默认深棕
	match element:
		Global.E_DamageElement.HeldArmor:
			fill = Color("b8bec5")
		Global.E_DamageElement.Fire:
			fill = Color("fd5237")
		Global.E_DamageElement.Ice:
			fill = Color("3ca5db")
		Global.E_DamageElement.Water:
			fill = Color("1fd3bf")
		Global.E_DamageElement.Electric:
			fill = Color("ffaa08")
		Global.E_DamageElement.Orange:
			fill = Color("ff8f1f")
		_:
			pass
	if element != Global.E_DamageElement.Normal:
		outline = fill.darkened(0.78)
	label.add_theme_color_override("font_color", fill)
	label.add_theme_color_override("font_outline_color", outline)

func _play() -> void:
	scale = Vector2(SCALE_START, SCALE_START)
	modulate.a = 0.0
	var tween := create_tween()
	## 弹出 + 淡入
	tween.tween_property(self, "scale", Vector2(SCALE_OVERSHOOT, SCALE_OVERSHOOT), POP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "modulate:a", 1.0, 0.08)
	## 上飘（与弹出同时开始，但持续更久）
	tween.parallel().tween_property(self, "position:y", position.y - RISE_DISTANCE, RISE_TIME) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	## 回落到正常大小
	tween.tween_property(self, "scale", Vector2.ONE, 0.1)
	## 飘到顶后马上开始淡出，不再滞空
	tween.parallel().tween_property(self, "modulate:a", 0.0, FADE_TIME).set_delay(FADE_DELAY)
	tween.tween_callback(queue_free)
