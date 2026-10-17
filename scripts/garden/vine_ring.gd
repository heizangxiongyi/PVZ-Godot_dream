extends Node2D

## 叶绿素藤蔓环（常驻装饰）的四件事：
##   1. 亮度保护 —— 抵消植物施肥大招时的 modulate 提亮
##   2. 相框悬停光标 —— 鼠标移上叉号/相框时变成手型
##   3. 卡槽遮罩 —— 把环伸进选卡槽区域的那部分像素裁掉（见第三段）
##   4. 点击收起 —— 点叉号，或点道具/卡片/植物时收起；点空地、阳光、金币不收起（见第四段）
##
## 另外第五段是「热区调试圈」（DEBUG_SHOW_HIT_CIRCLE），已调完关闭，需要时再打开。
##
## 为什么这些都写在这里：前两件都要求「每帧」跑一次，合并到同一个 _process 里，
## 不用为光标再挂一个子节点、再开一个 _process；第四件和光标共用同一套命中判定。

# ============================ 一、亮度保护 ============================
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

# ============================ 二、相框悬停光标 ============================
##
## 为什么要自己算、不能用 Button 自带的 mouse_default_cursor_shape：
##
## Godot 的 GUI 拾取是**按节点树顺序**遍历的，**不看 z_index**，谁在树里靠后就先被检查、
## 命中就立刻返回。而藤蔓环的相框分布在半径 120×0.8 = 96px 处，格子只有 76×95 ——
## 相框实际上伸到了邻居格子上面。于是「下面那一行」的格子 Button 会先被命中，
## 把鼠标事件吃掉，6 点方向的相框 Button 永远轮不到（鼠标移上去毫无反应）。
## 左边/上边的相框没事，是因为它们的邻居格子更早创建，反而排在后面被检查。
##
## 所以这里改成：由藤蔓环自己按几何位置判断鼠标在不在相框上，直接驱动系统光标。
## 好处是完全不受格子创建顺序影响，四个方向行为一致。
##
## 判断用的矩形直接取相框下那个 Button 的 get_rect()，不另写一份尺寸常量，
## 以后改相框大小只改场景就行。

## 相框节点名前缀（和 chlorophyll_vine_ring.gd 里的保持一致）
const BADGE_NAME_PREFIX := "相框"
## 每个相框下的空心 Button（尺寸 = 贴图尺寸，只用来量尺寸，不参与 GUI 拾取）
## 场景里已把它设成 mouse_filter = IGNORE：命中判定全由下面这套几何计算负责，
## 否则它那个方形按钮会在圆形热区的四角「吃掉」本该落到格子上的点击
const BADGE_HIT_NODE := "Button"

## 决定「收起藤蔓」的那个相框：9 点方向那个叉号（贴图是 close_button_round_90）
## 用节点名而不是位置，因为位置会按植物所在行动态分配，名字不会变
const BADGE_CLOSE_NAME := "相框_9点"

## 热区形状为「圆」的相框：贴图本身是圆的，方形热区会在四个角出现
## 「明明没压到按钮却变成手型」的假热区（方形 90×90 的四角离圆心 63px，远超半径 45）
## 三个相框是方的（SeedChooser_ImitaterAddOn），保持方形热区更贴合
const CIRCULAR_HIT_BADGES := ["相框_9点"]

## 圆形热区的半径系数：1.0 = 内切于方形热区（直径 = 短边）
## 贴图 90×90 → 满半径 45；实测 45 偏大，按需求定成 35px（35/45 ≈ 0.778）
## 换算到屏幕：35 × 环缩放 0.8 = 28px 半径（图标外缘是 36px，内收约 8px）
const CIRCLE_RADIUS_SCALE := 35.0 / 45.0

## 当前是否处于「鼠标压在相框上」的状态，用于只在状态切换时改动光标
var _badge_hovering: bool = false

# ============================ 四、点击收起 ============================
##
## 为什么不用 Button 的 pressed 信号：
##   和光标那一段是同一个根因 —— GUI 拾取按节点树顺序走、不看 z_index，
##   相框伸到了邻居格子上，点击会被下面那行的格子 Button 先吃掉。
##   所以这里在 _input 里自己判几何命中，抢在 GUI 之前把事件消费掉。
##
## 事件顺序（重要）：_input → GUI 拾取 → _unhandled_input。
##   放在 _input 里才能在格子 Button 之前拿到，并 set_input_as_handled() 截住它，
##   否则「收起藤蔓」的同时还会顺手点一下底下的格子。

## 收起动画参数：与展开（1 → 0.8，0.2 秒，TRANS_BACK + EASE_OUT）完全对偶
## 数值必须和 chlorophyll_vine_ring.gd 里的 RING_SCALE_START / RING_APPEAR_DURATION 保持一致
const COLLAPSE_TO_SCALE := 0.1
const COLLAPSE_DURATION := 0.2

## 环所在的分组。点任意地方收起时用 call_group 一次性收掉所有环 ——
## 同一时刻可能有多株植物都挂着环，点一次「别的东西」应该全收，不是只收最近那一株
const GROUP_NAME := &"chlorophyll_vine_rings"

## 是否正在收起（防重复触发，也用来让 _process 停下来）
var _collapsing: bool = false

## 出生帧号。喂叶绿素的那一次点击有可能在同一帧被新挂上的环收到，
## 不加这层判断会出现「刚展开就立刻收起」
var _spawn_frame: int = 0

# ============================ 三、卡槽遮罩 ============================
##
## 问题：环的 z_index 是 999，而卡槽所在画布游戏中是 layer = -1，
## 所以第一行植物上的环会压在卡槽木板上。
##
## 做法：不降层级（降了就全被植物/僵尸挡住），改成让环「自己少画一块」——
## 像素落在卡槽屏幕矩形里就丢弃，看起来像钻进了卡槽底下。
## 僵尸、植物、卡槽完全不受影响，因为它们的绘制没经过这个材质。
##
## 真正裁像素的是 shaders/my_shader/vine_card_slot_mask.gdshader，
## 这里只负责每帧把 CardSlotVineMask 算好的矩形推进材质（值没变就不推）。
##
## 注意：环体和 4 个相框共用同一个 ShaderMaterial（场景里的 SubResource），
## 所以四个相框也会一起被裁 —— 视觉上才是「整串藤蔓都钻到卡槽底下」，
## 不会出现「环没了但相框浮在卡槽上面」的怪画面。

## 需要写入遮罩参数的 Sprite（环体 + 4 个相框）
var _mask_sprites: Array[Sprite2D] = []
## 上一次写进材质的参数，用于跳过重复写入
var _last_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)
var _last_mask_on: bool = false

# ============================ 五、热区调试（调完关掉） ============================
##
## 目的：在实机里直接看到「叉号的圆形热区到底多大」，跟贴图比一比就知道半径合不合适。
##
## 做法：在环下面挂一个 z = 1001 的子节点（压在相框 1000 之上），
##       每帧把位置/缩放同步成叉号的，然后在它自己的 draw 回调里画一个圆。
##
## 为什么不在本节点的 _draw() 里画：本节点的绘制发生在子节点之前，
## 画出来的圆会被叉号贴图整个盖住 —— 而这个圆半径正好等于贴图半径，等于看不见。
##
## ⚠️ 调完把 DEBUG_SHOW_HIT_CIRCLE 改回 false：那时子节点根本不会创建，零开销。

## 2026-10-17 已调完（半径 35px / 45px），改成 false。
## 要复看的时候把它改回 true 即可，子节点会重新创建。
const DEBUG_SHOW_HIT_CIRCLE := false
## 用青色而不是红色：叉号本身就是红的，青色描边压上去才看得清
const DEBUG_HIT_FILL := Color(0.10, 1.00, 0.85, 0.30)
const DEBUG_HIT_LINE := Color(0.10, 1.00, 0.85, 0.95)
const DEBUG_HIT_LINE_WIDTH := 2.0

var _debug_circle: Node2D = null
var _debug_radius: float = 0.0


func _ready() -> void:
	_base_modulate = modulate
	add_to_group(GROUP_NAME)
	_spawn_frame = Engine.get_process_frames()
	_collect_mask_sprites()
	## 相机/窗口缩放变化时也要重算，避免鼠标到相框的映射跑到旧坐标上
	get_viewport().size_changed.connect(_on_viewport_size_changed)

func _exit_tree() -> void:
	## 环被销毁时（植物被铲、场景切换）如果光标还停在手型，要还回去，否则光标会一直卡住
	if _badge_hovering:
		_badge_hovering = false
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

func _on_viewport_size_changed() -> void:
	## 换分辨率后鼠标坐标会跳一下，强制在下一帧重新判定
	_badge_hovering = false

func _process(_delta: float) -> void:
	## 收起过程中不再管光标/遮罩：相框已经藏了，环正在缩小，
	## 这时候还去判手型只会闪烁
	if _collapsing:
		return
	_update_mask()
	_update_badge_cursor()
	_update_modulate_guard()
	if DEBUG_SHOW_HIT_CIRCLE:
		_update_debug_circle()

# ---------------------------------------------------------------- 热区调试

func _update_debug_circle() -> void:
	if _debug_circle == null:
		_debug_circle = Node2D.new()
		_debug_circle.name = "DebugHitCircle"
		## 绝对值层级：越过 4 个相框(1000)，否则会被叉号贴图压住
		_debug_circle.z_as_relative = false
		_debug_circle.z_index = 1001
		_debug_circle.draw.connect(_on_debug_circle_draw)
		add_child(_debug_circle)
	var badge := get_node_or_null(BADGE_CLOSE_NAME) as Node2D
	if badge == null or not badge.visible:
		_debug_circle.visible = false
		return
	var hit := badge.get_node_or_null(BADGE_HIT_NODE) as Control
	if hit == null:
		_debug_circle.visible = false
		return
	## 和 _is_in_badge_hit_area() 用的是同一个公式，改那边这里自动跟着变
	_debug_radius = minf(hit.size.x, hit.size.y) * 0.5 * CIRCLE_RADIUS_SCALE
	_debug_circle.visible = true
	_debug_circle.position = badge.position
	_debug_circle.scale = badge.scale
	_debug_circle.queue_redraw()

func _on_debug_circle_draw() -> void:
	if _debug_circle == null:
		return
	_debug_circle.draw_circle(Vector2.ZERO, _debug_radius, DEBUG_HIT_FILL)
	_debug_circle.draw_arc(Vector2.ZERO, _debug_radius, 0.0, TAU, 64, DEBUG_HIT_LINE, DEBUG_HIT_LINE_WIDTH)

# ---------------------------------------------------------------- 卡槽遮罩

func _collect_mask_sprites() -> void:
	_mask_sprites.clear()
	var self_sprite := get_node_or_null("Sprite") as Sprite2D
	if self_sprite != null and self_sprite.material is ShaderMaterial:
		_mask_sprites.append(self_sprite)
	for child in get_children():
		if not child.name.begins_with(BADGE_NAME_PREFIX):
			continue
		var badge := child as Sprite2D
		if badge != null and badge.material is ShaderMaterial:
			_mask_sprites.append(badge)


func _update_mask() -> void:
	if _mask_sprites.is_empty():
		return
	var on: bool = CardSlotVineMask.mask_on
	var uv: Vector4 = CardSlotVineMask.mask_uv
	## 值没变就跳过：稳定状态下这里每帧只做一次比较，零 shader 写入
	if on == _last_mask_on and (not on or uv == _last_mask_uv):
		return
	_last_mask_on = on
	_last_mask_uv = uv
	for sp in _mask_sprites:
		var mat := sp.material as ShaderMaterial
		if mat == null:
			continue
		mat.set_shader_parameter("mask_enabled", on)
		if on:
			mat.set_shader_parameter("mask_rect_uv", uv)


## 屏幕坐标点是否落在卡槽遮罩矩形内（UV 空间比较）
func _is_in_card_slot_mask() -> bool:
	if not CardSlotVineMask.mask_on:
		return false
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return false
	var p: Vector2 = get_viewport().get_mouse_position()
	var u: float = p.x / vp.x
	var v: float = p.y / vp.y
	var m: Vector4 = CardSlotVineMask.mask_uv
	return u >= m.x and u <= m.z and v >= m.y and v <= m.w

# ---------------------------------------------------------------- 光标

func _update_badge_cursor() -> void:
	if _is_mouse_over_badge():
		_badge_hovering = true
		## 每帧重设，而不是只在进入时设一次：
		## 因为抢走 hover 的那个格子 Button 会在 hover 变化时把光标改回箭头，
		## 只设一次会被它盖掉，表现就是「手型闪一下又变回箭头」。
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	elif _badge_hovering:
		_badge_hovering = false
		_restore_cursor()

## 把光标还给引擎：按当前真正 hover 的控件自己的光标形状来设，不要一刀切设成箭头，
## 否则「从相框直接划到卡槽上」这一下会把卡槽的手型光标误清掉。
func _restore_cursor() -> void:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	## Control.CursorShape 和 DisplayServer.CursorShape 是两套枚举，GDScript 里不能互相转换
	## （枚举也不能当函数强转），所以只区分项目里真正用到的两种：手型和箭头
	if hovered != null and hovered.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	else:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

## 鼠标是否压在任意一个相框（叉号 + 三个相框）上
func _is_mouse_over_badge() -> bool:
	## 被卡槽遮罩裁掉的相框是「看不见的」，不能再让光标变手型，
	## 否则会出现「鼠标在卡槽上却显示手型、但什么都点不到」的幽灵热区
	if _is_in_card_slot_mask():
		return false
	for child in get_children():
		if not child.name.begins_with(BADGE_NAME_PREFIX):
			continue
		if _is_in_badge_hit_area(child):
			return true
	return false

## 鼠标是否压在叉号上（只认 9 点那个，收起藤蔓用）
func _is_mouse_over_close() -> bool:
	if _is_in_card_slot_mask():
		return false
	var close_badge := get_node_or_null(BADGE_CLOSE_NAME)
	if close_badge == null:
		return false
	return _is_in_badge_hit_area(close_badge)

## 某个相框是否被鼠标命中（纯几何，不看 GUI 拾取顺序）
func _is_in_badge_hit_area(badge: Node) -> bool:
	var hit := badge.get_node_or_null(BADGE_HIT_NODE) as Control
	if hit == null or not hit.is_visible_in_tree():
		return false
	## get_local_mouse_position() 已经把父级（环）的缩放、相框自身的缩放都算进去了，
	## 返回的是「以控件左上角为原点」的坐标。
	## 注意别用 hit.get_rect()：它返回的是 Rect2(position, size)，position 是父坐标系的，
	## 直接拿去比本地鼠标会错位（这是个很容易踩的坑）。
	var lm: Vector2 = hit.get_local_mouse_position()
	var sz: Vector2 = hit.size
	## 圆形热区：比「到中心的距离」，不是比矩形边界
	if CIRCULAR_HIT_BADGES.has(String(badge.name)):
		var radius: float = minf(sz.x, sz.y) * 0.5 * CIRCLE_RADIUS_SCALE
		return lm.distance_to(sz * 0.5) <= radius
	return lm.x >= 0.0 and lm.y >= 0.0 and lm.x <= sz.x and lm.y <= sz.y

# ---------------------------------------------------------------- 收起

## 鼠标事件在 GUI 拾取之前到达，所以这里能抢在格子 Button 前面处理点击
##
## 收起条件是：**点到了「有东西」的地方**，不是空地。
##   - 叉号 → 收起，并吃掉这次点击，避免同一次点击又落到下面格子上
##   - 手持物（铲子/手套/水壶/杀虫剂/肥料/叶绿素/植物卡）、卡槽卡片、植物/墓碑
##     → 收起，但**不拦事件**，让点击该干啥干啥
##   - 空草地、屏幕空白、阳光、金币 → **什么都不做**（捡阳光不该顺手把藤蔓收掉）
func _input(event: InputEvent) -> void:
	if _collapsing:
		return
	## 出生那一帧的点击不算：喂叶绿素本身就是一次点击，
	## 不加这层保护会出现「刚展开就立刻收起」
	if Engine.get_process_frames() <= _spawn_frame:
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if _is_mouse_over_close():
		## 必须消费掉：否则同一个点击还会落到底下格子的 Button 上，
		## 表现就是「藤蔓收起了，顺手把格子也点了一下」
		get_viewport().set_input_as_handled()
		get_tree().call_group(GROUP_NAME, "collapse")
		return
	## 点空地不收：空地本来就没有任何交互，顺手把藤蔓收掉纯属打扰
	if not _is_click_on_something():
		return
	## 用 call_group 而不是 collapse()：同一时刻可能有多株植物都挂着环，
	## 点一次别的东西应该把它们一起收掉，而不是只收当前这一株
	get_tree().call_group(GROUP_NAME, "collapse")

## 当前这次点击是不是落在「有交互意义的东西」上（而不是空地）
##
## 判定顺序按照「便宜且确定」优先：
func _is_click_on_something() -> bool:
	var game := Global.main_game
	if game == null:
		return false

	## 1. 手上有东西（铲子、手套、水壶、杀虫剂、肥料、叶绿素、植物卡…）
	##    这时点哪儿都会把它用掉/放下，收环完全合理
	var hm := game.hand_manager
	if hm != null and hm.curr_hm_status != HandManager.E_HandManagerStatus.Null:
		return true

	## 2. 鼠标在选卡槽上（点卡片选中、点已选卡片放回）
	if Global.is_mouse_on_card_slot:
		return true

	## 3. 剩下的只认「格子里的东西」：植物 / 墓碑 / 弹坑
	##
	##    不把「格子以外的控件」一律当有东西 —— 那样阳光、金币也会触发收起，
	##    而这两样点了纯粹是捡钱，跟藤蔓没关系，收掉纯属多余。
	##    所以这里反过来：找不到所属格子 → 直接判空地。
	##
	##    UI 的几个空容器（UIRemindWord / LevelInfo / All_UI）都是 mouse_filter=IGNORE，
	##    不会抢 hover，所以这里读到 null 就是真空地。
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered == null:
		return false
	return _cell_has_something(_find_plant_cell(hovered))

## 格子里有没有东西（植物 / 墓碑 / 弹坑）
func _cell_has_something(cell: PlantCell) -> bool:
	if cell == null:
		return false
	for p in cell.plant_in_cell.values():
		if is_instance_valid(p):
			return true
	if is_instance_valid(cell.tombstone) or is_instance_valid(cell.crater):
		return true
	return false

## 从控件往上找它所属的植物格子（格子 Button 是 PlantCell 的子节点）
func _find_plant_cell(node: Node) -> PlantCell:
	var n := node
	while n != null:
		var cell := n as PlantCell
		if cell != null:
			return cell
		n = n.get_parent()
	return null

## 收起藤蔓：反向播放展开动画，播完销毁自己
## 方向对偶（展开是 0.1 → 0.8，先长环后面相框）：
##   收起 = 先收相框，再把环缩回 0.1，缓动从 EASE_OUT 换成 EASE_IN，回弹方向相反
func collapse() -> void:
	if _collapsing:
		return
	_collapsing = true
	for child in get_children():
		if child.name.begins_with(BADGE_NAME_PREFIX):
			## 只关相框本身：它下面的 Button 是子节点，会跟着一起失效
			child.visible = false
	if _badge_hovering:
		_badge_hovering = false
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(COLLAPSE_TO_SCALE, COLLAPSE_TO_SCALE), COLLAPSE_DURATION)
	tween.set_ease(Tween.EASE_IN)
	tween.set_trans(Tween.TRANS_BACK)
	## queue_free 而不是 visible = false：植物上「有没有环」是按节点存在与否判断的，
	## 留着隐藏节点会导致之后再喂叶绿素也挂不上来
	tween.finished.connect(queue_free)

# ---------------------------------------------------------------- 亮度

func _update_modulate_guard() -> void:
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
