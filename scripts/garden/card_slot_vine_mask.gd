extends Node
class_name CardSlotVineMask

## 卡槽「只遮藤蔓」遮罩 —— 全局唯一的管理节点
##
## 解决的问题：
##   藤蔓环 z_index = 4001，卡槽所在画布游戏中 layer = -1，
##   于是第一行植物上的藤蔓环会压在卡槽木板上。
##
## 为什么不直接把藤蔓环降层（那一套已经试过、被回滚了）：
##   藤蔓环降到卡槽下面（layer -2）就不再挡卡槽，但同时也被植物、僵尸、
##   小推车、前景草全部挡住 —— 代价太大。
##
## 本方案的做法：
##   藤蔓环层级完全不动（4001，压在植物 / 僵尸 / 子弹 / 爆炸之上），
##   只在「卡槽那块屏幕区域」里把藤蔓的像素丢掉（见
##   shaders/my_shader/vine_card_slot_mask.gdshader）。
##   结果：视觉上藤蔓像是钻进了卡槽底下，而僵尸、植物、卡槽本身
##   一根线都不受影响 —— 因为它们的绘制压根没经过这个 shader。
##
## 本节点的职责只有一件：每帧算出卡槽在屏幕上的矩形，
## 写进静态变量给藤蔓环的 shader 用。

# ============================ 可调参数 ============================

## 总开关：false 时藤蔓恢复原样（重新压在卡槽上面）
const MASK_ENABLED := true

## 在卡槽矩形基础上向外扩的像素数（正数变大 / 负数变小），用来微调边界
const RECT_EXPAND := 0.0

## 卡牌还没生成时（开局第一帧）的兜底矩形，取自 SeedBank.png 的尺寸
const FALLBACK_RECT := Rect2(150.0, 0.0, 446.0, 87.0)

## 卡槽容器的候选路径（相对主场景根节点），按优先级从高到低尝试：
##   1. CardSlotBattle —— 真正画木纹底条的那个 PanelContainer，尺寸最贴近视觉上的卡槽
##   2. CardSlotContainer —— 外层容器（含铲子/手套），尺寸可能更大
## 为什么是两条 Battle 路径：CardSlotBattle 会被 card_manager 里那句
##   card_slot_battle.reparent(card_slot_container)
## 在「选卡 → 游戏中」时换一次父节点，所以同一个面板在两个阶段路径不同：
##   游戏中   → CardSlotRoot/CardSlotContainer/CardSlotBattle
##   选卡阶段 → CardSlotRoot/CardSlotNorm/CardSlotBattle
## 两条都写上，哪个阶段都能定位到；最后那个 Container 是不带底条时的兜底。
const CARD_SLOT_CANDIDATE_PATHS := [
	"CanvasLayerCardSlot/CardSlotRoot/CardSlotContainer/CardSlotBattle",
	"CanvasLayerCardSlot/CardSlotRoot/CardSlotNorm/CardSlotBattle",
	"CanvasLayerCardSlot/CardSlotRoot/CardSlotContainer",
]

## 天气站 Editbox 的候选路径（相对主场景根节点）
## 天气站和卡槽一样享受藤蔓遮罩：藤蔓伸进天气站区域的像素也会被裁掉
const WEATHER_STATION_CANDIDATE_PATHS := [
	"CanvasLayerCardSlot/WeatherStation/Editbox",
	"CanvasLayerUI/WeatherStation/Editbox",
]

## 铲子 / 手套按钮的候选路径（相对主场景根节点）
## 这两个按钮并排在卡槽右端（UIShovel 宽 70、UIGlove 紧跟其后宽 70），
## 谁显示谁不显示由游戏逻辑控制（初始都是 visible = false），
## 所以这里只取**当前可见的那几个**，再用 merge 合成一块矩形交给 shader。
## ⚠️ 两者之间的空位一并被裁掉没关系 —— 那里本来就没东西可画。
const TOOL_CANDIDATE_PATHS := [
	"CanvasLayerCardSlot/CardSlotRoot/CardSlotContainer/ShovelContainer/UIShovel",
	"CanvasLayerCardSlot/CardSlotRoot/CardSlotContainer/ShovelContainer/UIGlove",
]

## 调试开关：true 时用蓝色半透明画出遮罩矩形，方便调试边界
## 调试合适后改成 false 即可取消
const DEBUG_DRAW_MASK := false

# ============================ 给 shader 的共享数据 ============================
## 卡槽矩形：屏幕 UV 空间的 (left, top, right, bottom)，0~1
static var mask_uv: Vector4 = Vector4.ZERO
## 天气站矩形：屏幕 UV 空间的 (left, top, right, bottom)，0~1
static var weather_mask_uv: Vector4 = Vector4.ZERO
## 铲子 + 手套按钮的并集矩形：屏幕 UV 空间的 (left, top, right, bottom)，0~1
## 两个按钮都不可见时是 ZERO（= 空矩形，不会误裁任何像素）
static var tool_mask_uv: Vector4 = Vector4.ZERO
## 是否生效（找不到卡槽 / 卡槽隐藏时为 false）
static var mask_on: bool = false

# ============================ 内部状态 ============================
var _target: Control = null
var _debug_card_rect: ColorRect = null
var _debug_weather_rect: ColorRect = null
var _debug_tool_rect: ColorRect = null


func _ready() -> void:
	mask_on = false
	mask_uv = Vector4.ZERO
	weather_mask_uv = Vector4.ZERO
	tool_mask_uv = Vector4.ZERO
	if DEBUG_DRAW_MASK:
		_debug_card_rect = ColorRect.new()
		_debug_card_rect.color = Color(0.0, 0.3, 1.0, 0.35)
		_debug_card_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_debug_card_rect)
		_debug_weather_rect = ColorRect.new()
		_debug_weather_rect.color = Color(1.0, 0.5, 0.0, 0.35)
		_debug_weather_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_debug_weather_rect)
		_debug_tool_rect = ColorRect.new()
		_debug_tool_rect.color = Color(0.0, 1.0, 0.2, 0.35)
		_debug_tool_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_debug_tool_rect)


func _process(_delta: float) -> void:
	if not MASK_ENABLED:
		mask_on = false
		return
	if _target == null or not is_instance_valid(_target):
		_target = _find_card_slot_container()
		if _target == null:
			mask_on = false
			return
	## 卡槽整块隐藏时（比如某些剧情/结算状态）不该继续裁藤蔓
	if not _target.is_visible_in_tree():
		mask_on = false
		return
	var r: Rect2 = _target.get_global_rect()
	## 开局卡牌还没生成时容器尺寸是 0，用一个安全兜底，避免遮罩抽搐
	if r.size.x < 10.0 or r.size.y < 10.0:
		r = FALLBACK_RECT
	var card_rect := r.grow(RECT_EXPAND)
	## 天气站矩形（独立，不与卡槽合并）
	var ws_rect: Rect2 = _get_weather_station_rect()
	## 铲子 / 手套按钮矩形（两者取并集）
	var tool_rect: Rect2 = _get_tool_rect()
	## 分别写入三块矩形
	_apply_card_rect(card_rect)
	_apply_weather_rect(ws_rect)
	_apply_tool_rect(tool_rect)
	mask_on = true
	## 调试：画出三个遮罩矩形（蓝色=卡槽，橙色=天气站，绿色=铲子/手套）
	if DEBUG_DRAW_MASK:
		if _debug_card_rect != null:
			_debug_card_rect.position = card_rect.position
			_debug_card_rect.size = card_rect.size
			_debug_card_rect.visible = true
		if _debug_weather_rect != null:
			if ws_rect.size.x > 0.0 and ws_rect.size.y > 0.0:
				_debug_weather_rect.position = ws_rect.position
				_debug_weather_rect.size = ws_rect.size
				_debug_weather_rect.visible = true
			else:
				_debug_weather_rect.visible = false
		if _debug_tool_rect != null:
			if tool_rect.size.x > 0.0 and tool_rect.size.y > 0.0:
				_debug_tool_rect.position = tool_rect.position
				_debug_tool_rect.size = tool_rect.size
				_debug_tool_rect.visible = true
			else:
				_debug_tool_rect.visible = false


func _apply_card_rect(r: Rect2) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	mask_uv = Vector4(
		r.position.x / vp.x,
		r.position.y / vp.y,
		r.end.x / vp.x,
		r.end.y / vp.y,
	)


func _apply_weather_rect(r: Rect2) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		weather_mask_uv = Vector4.ZERO
		return
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		weather_mask_uv = Vector4.ZERO
		return
	weather_mask_uv = Vector4(
		r.position.x / vp.x,
		r.position.y / vp.y,
		r.end.x / vp.x,
		r.end.y / vp.y,
	)


func _apply_tool_rect(r: Rect2) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		tool_mask_uv = Vector4.ZERO
		return
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		tool_mask_uv = Vector4.ZERO
		return
	tool_mask_uv = Vector4(
		r.position.x / vp.x,
		r.position.y / vp.y,
		r.end.x / vp.x,
		r.end.y / vp.y,
	)


func _find_card_slot_container() -> Control:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	var first_found: Control = null
	for path in CARD_SLOT_CANDIDATE_PATHS:
		var c := scene.get_node_or_null(path) as Control
		if c == null:
			continue
		if first_found == null:
			first_found = c
		## 尺寸合理的优先用；开局卡牌还没生成时尺寸是 0，先记下再继续找下一个
		if c.get_global_rect().size.x >= 10.0:
			return c
	## 全都没尺寸也返回第一个找到的：_process 里会用 FALLBACK_RECT 兜底，
	## 等卡牌生成、尺寸变正常后自动切过去（因为每帧都重新读 rect）
	return first_found


## 获取天气站的屏幕矩形（仅 Editbox 主显示区域）
## 注意：不合并 Editbox2（下方倒计时条），否则遮罩矩形会变高，
## 裁到第一行植物上方 12 点钟方向的相框
## 天气站隐藏或找不到时返回空矩形
func _get_weather_station_rect() -> Rect2:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return Rect2()
	for path in WEATHER_STATION_CANDIDATE_PATHS:
		var editbox := scene.get_node_or_null(path) as Control
		if editbox == null:
			continue
		if not editbox.is_visible_in_tree():
			return Rect2()
		return editbox.get_global_rect()
	return Rect2()


## 获取铲子 / 手套按钮的屏幕矩形（两者并排，取并集）
## 只统计**当前可见**的：初始两个都是 visible = false，
## 谁被玩家摆到快捷栏上谁才可见；都不可见时返回空矩形（= 不裁任何像素）
## 注意用 get_global_rect() 而不是 position/size —— 这两个节点的
## anchors_preset 是右上角锚定，position 是相对父容器的，不能直接用
func _get_tool_rect() -> Rect2:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return Rect2()
	var merged := Rect2()
	var found := false
	for path in TOOL_CANDIDATE_PATHS:
		var btn := scene.get_node_or_null(path) as Control
		if btn == null:
			continue
		if not btn.is_visible_in_tree():
			continue
		var r: Rect2 = btn.get_global_rect()
		if r.size.x < 1.0 or r.size.y < 1.0:
			continue
		merged = r if not found else merged.merge(r)
		found = true
	return merged if found else Rect2()
