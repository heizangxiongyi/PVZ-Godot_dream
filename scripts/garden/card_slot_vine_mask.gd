extends Node
class_name CardSlotVineMask

## 卡槽「只遮藤蔓」遮罩 —— 全局唯一的管理节点
##
## 解决的问题：
##   藤蔓环 z_index = 999，卡槽所在画布游戏中 layer = -1，
##   于是第一行植物上的藤蔓环会压在卡槽木板上。
##
## 为什么不直接把藤蔓环降层（那一套已经试过、被回滚了）：
##   藤蔓环降到卡槽下面（layer -2）就不再挡卡槽，但同时也被植物、僵尸、
##   小推车、前景草全部挡住 —— 代价太大。
##
## 本方案的做法：
##   藤蔓环层级完全不动（还是 999，压在植物 / 僵尸之上），
##   只在「卡槽那块屏幕区域」里把藤蔓的像素丢掉（见
##   shaders/my_shader/vine_card_slot_mask.gdshader）。
##   结果：视觉上藤蔓像是钻进了卡槽底下，而僵尸、植物、卡槽本身
##   一根线都不受影响 —— 因为它们的绘制压根没经过这个 shader。
##
## 本节点的职责只有两件：
##   1. 每帧算出卡槽在屏幕上的矩形，写进静态变量给藤蔓环的 shader 用
##   2. 维护那个蓝色半透明参考矩形（调试用，便于目视确认范围）

# ============================ 可调参数 ============================

## 总开关：false 时藤蔓恢复原样（重新压在卡槽上面）
const MASK_ENABLED := true

## 是否显示蓝色参考矩形。位置/大小确认好之后改成 false 即可隐藏。
## 它只是一块 mouse_filter = IGNORE 的纯视觉色块，不挡任何点击。
const SHOW_DEBUG_RECT := false

## 参考矩形颜色（蓝色半透明）
const DEBUG_RECT_COLOR := Color(0.20, 0.55, 1.0, 0.28)

## 在卡槽矩形基础上向外扩的像素数（正数变大 / 负数变小），用来微调
const RECT_EXPAND := 0.0

## ── 手动模式（想一点点调矩形时用这个，最省事）──
## true  → 完全忽略卡槽的实际位置，直接用下面的 MANUAL_RECT（屏幕像素）
## false → 自动跟随卡槽底板（推荐日常使用）
## 两种模式都会显示蓝色参考框，肉眼就能看出边界对不对。
const USE_MANUAL_RECT := false
const MANUAL_RECT := Rect2(150.0, 0.0, 500.0, 90.0)

## 卡牌还没生成时（开局第一帧）的兜底矩形，取自 SeedBank.png 的尺寸
const FALLBACK_RECT := Rect2(150.0, 0.0, 446.0, 87.0)

## 卡槽容器的候选路径（相对主场景根节点），按优先级从高到低尝试：
##   1. CardSlotBattle —— 真正画木纹底条的那个 PanelContainer，尺寸最贴近视觉上的卡槽
##   2. CardSlotContainer —— 外层容器（含铲子/手套），尺寸可能更大
## 两个都拿不到合理尺寸时才用 FALLBACK_RECT。
## 卡槽容器的候选路径（相对主场景根节点），按优先级从高到低尝试。
## 为什么是两条：CardSlotBattle 这个「木纹底条」会被 card_manager 里那句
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

# ============================ 给 shader 的共享数据 ============================
## 屏幕 UV 空间的 (left, top, right, bottom)，0~1
static var mask_uv: Vector4 = Vector4.ZERO
## 是否生效（找不到卡槽 / 卡槽隐藏时为 false）
static var mask_on: bool = false

# ============================ 内部状态 ============================
var _target: Control = null
var _debug_rect: ColorRect = null


func _ready() -> void:
	mask_on = false
	mask_uv = Vector4.ZERO
	if SHOW_DEBUG_RECT:
		_debug_rect = ColorRect.new()
		_debug_rect.name = "DebugRect"
		_debug_rect.color = DEBUG_RECT_COLOR
		## 绝不能吃鼠标事件，否则会挡住卡槽的悬停/点击
		_debug_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_debug_rect.visible = false
		add_child(_debug_rect)


func _process(_delta: float) -> void:
	if not MASK_ENABLED:
		mask_on = false
		if _debug_rect != null:
			_debug_rect.visible = false
		return
	## 手动模式：不查节点、不跟随，直接用写死的矩形，方便逐像素调
	if USE_MANUAL_RECT:
		var mr: Rect2 = MANUAL_RECT.grow(RECT_EXPAND)
		_apply_rect(mr)
		_sync_debug_rect(mr)
		return
	if _target == null or not is_instance_valid(_target):
		_target = _find_card_slot_container()
		if _target == null:
			mask_on = false
			if _debug_rect != null:
				_debug_rect.visible = false
			return
	## 卡槽整块隐藏时（比如某些剧情/结算状态）不该继续裁藤蔓
	if not _target.is_visible_in_tree():
		mask_on = false
		if _debug_rect != null:
			_debug_rect.visible = false
		return
	var r: Rect2 = _target.get_global_rect()
	## 开局卡牌还没生成时容器尺寸是 0，用一个安全兜底，避免遮罩抽搐
	if r.size.x < 10.0 or r.size.y < 10.0:
		r = FALLBACK_RECT
	r = r.grow(RECT_EXPAND)
	_apply_rect(r)
	_sync_debug_rect(r)


func _sync_debug_rect(r: Rect2) -> void:
	if _debug_rect == null:
		return
	_debug_rect.visible = true
	_debug_rect.position = r.position
	_debug_rect.size = r.size


func _apply_rect(r: Rect2) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		mask_on = false
		return
	mask_uv = Vector4(
		r.position.x / vp.x,
		r.position.y / vp.y,
		r.end.x / vp.x,
		r.end.y / vp.y,
	)
	mask_on = true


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
