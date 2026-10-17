extends Node2D

## 相框底部的「阳光消耗」条带 —— 纯 Node2D + draw_* 自绘
##
## 为什么自绘：
## 以前用过 Panel / ColorRect / Label / TextureRect（Control 体系），
## 那套东西有 offset、anchor、size、容器、layout_direction、text_direction 好几层，
## 编辑器里看到的和运行时的实际位置会因为其中某一层而对不上（来回折腾过很多轮）。
## 这里全部走 Node2D 的绘图接口：坐标就是纯像素，「算出来在哪就画在哪」，
## 没有任何布局系统能在中间改动它。
##
## 本地坐标系（挂在相框下，自身 position = (0, 22)）：
##   条带左上角 = (-40, 0)，尺寸 80×20
##   底部 5px 会被前景木框（FrameFront）压住，所以内容只排在上方 15px 内
##
## 排版规则：
##   - **数字始终水平居中**（数字中心 = 条带中心，本地 x = 0）
##   - **太阳图标紧贴数字右边界**（数字右边界 + 1px），数字变宽/变窄时图标自动跟着走

## 条带几何
const STRIP_LEFT := -40.0
const STRIP_WIDTH := 80.0
const STRIP_HEIGHT := 20.0
## 内容可用高度（底部 5px 让给木框）
const CONTENT_HEIGHT := 15.0

## 配色：底色取参考图实测 rgb(185,165,134)，顶边 1px 深棕
const BG_COLOR := Color(185.0 / 255.0, 165.0 / 255.0, 134.0 / 255.0, 1.0)
const EDGE_COLOR := Color(90.0 / 255.0, 46.0 / 255.0, 20.0 / 255.0, 1.0)
const EDGE_HEIGHT := 1.0

## 数字：和种子卡同款字体、1px 同色描边（当加粗用）
## 颜色从常量改成变量：阳光不足时 vine_ring.gd 会把它设成红色
const FONT_FILE := preload("res://assets/fonts/simhei.ttf")
const FONT_SIZE := 14
var text_color: Color = Color(33.0 / 255.0, 18.0 / 255.0, 9.0 / 255.0, 1.0)
const TEXT_OUTLINE_SIZE := 1

## 太阳图标（从卡背 SeedPacket_Larger.png 抠出来的透明底版本）
const SUN_ICON := preload("res://assets/image/ui/ui_card/SunIcon.png")
const SUN_ICON_HEIGHT := 14.0
const SUN_ICON_GAP := 1.0

var _text: String = ""

## 设置要显示的数字（阳光消耗）。只改数据，重绘交给 queue_redraw
func setup(text: String) -> void:
	if _text == text:
		return
	_text = text
	queue_redraw()

## 设置字体颜色（阳光不足时 vine_ring.gd 会把它设成红色）
func set_text_color(color: Color) -> void:
	if text_color == color:
		return
	text_color = color
	queue_redraw()

func _draw() -> void:
	var font: Font = FONT_FILE
	var icon: Texture2D = SUN_ICON

	## ① 条带底色 + 顶边线
	draw_rect(Rect2(STRIP_LEFT, 0.0, STRIP_WIDTH, STRIP_HEIGHT), BG_COLOR, true)
	draw_rect(Rect2(STRIP_LEFT, 0.0, STRIP_WIDTH, EDGE_HEIGHT), EDGE_COLOR, true)

	## ② 数字水平居中，图标紧跟数字右边界（数字宽度变了图标自动跟着挪）
	var text_size: Vector2 = font.get_string_size(
		_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE
	)
	var icon_w: float = SUN_ICON_HEIGHT * float(icon.get_width()) / maxf(float(icon.get_height()), 1.0)
	## 条带横跨 -40~40，中心即本地 x=0，所以数字中心放 0 就是居中
	var x0: float = -text_size.x * 0.5
	var icon_x: float = x0 + text_size.x + SUN_ICON_GAP

	## ③ 数字：draw_string 的 pos 是基线，要自己算垂直居中
	var ascent: float = font.get_ascent(FONT_SIZE)
	var descent: float = font.get_descent(FONT_SIZE)
	var baseline_y: float = (CONTENT_HEIGHT - (ascent + descent)) * 0.5 + ascent
	var text_pos := Vector2(x0, baseline_y)
	## 先画描边再画本体，避免描边盖住字芯
	draw_string_outline(
		font, text_pos, _text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, TEXT_OUTLINE_SIZE, text_color
	)
	draw_string(font, text_pos, _text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, text_color)

	## ④ 太阳图标：紧贴数字右边界之后，垂直居中
	var icon_rect := Rect2(
		icon_x,
		(CONTENT_HEIGHT - SUN_ICON_HEIGHT) * 0.5,
		icon_w,
		SUN_ICON_HEIGHT
	)
	draw_texture_rect(icon, icon_rect, false)
