extends Node2D

## 叶绿素藤蔓环（常驻装饰）的四件事：
##   1. 亮度保护 —— 抵消植物施肥大招时的 modulate 提亮
##   2. 相框悬停光标 —— 鼠标移上叉号/相框时变成手型
##   3. 卡槽遮罩 —— 把环伸进选卡槽区域的那部分像素裁掉（见第三段）
##   4. 点击收起 —— 白名单：叉号 / 卡槽卡片 / 铲子·手套·水壶·肥料·杀虫剂·叶绿素（见第四段）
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

## 相框里那个展示植物的节点名（和 chlorophyll_vine_ring.gd 的 BADGE_PLANT_NODE_NAME 一致）
const BADGE_PLANT_NODE := "BadgeShowPlant"
## 相框底部阳光条带的节点名（Node2D，由 chlorophyll_vine_ring.gd 运行时创建，
## 脚本 scripts/garden/badge_sun_cost.gd 用 draw_* 自绘，没有子节点）
## 给这个节点设 modulate，整个条带一次补全
const BADGE_COST_STRIP_NODE := "SunCost"

## 是否让相框里的展示植物保持「原始配色」
##
## 环的 modulate 在场景里是 1.3（提亮，让藤蔓看着发光），而 modulate 是**向下乘给
## 所有子节点**的 —— 于是相框里的辣椒、寒冰菇也被一起提亮 1.3 倍，颜色整体发白，
## 和游戏里同一株植物对不上。
## 打开这个开关：给展示植物补一个反向 modulate，让「环 × 相框 × 植物」的最终亮度恒为 1.0。
## 想让它跟着一起亮（当成魔法特效）就改成 false，改一行就回去。
const BADGE_PLANT_TRUE_COLOR := true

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

## 上一次的阳光不足状态（badge_name → bool），只在变化时才更新视觉，避免每帧设材质
var _last_insufficient_state: Dictionary = {}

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

## 展开动画参数：与收起（0.8 → 0.1，0.2 秒，TRANS_BACK + EASE_IN）完全对偶
const APPEAR_FROM_SCALE := 0.1
const APPEAR_DURATION := 0.2

## 展开动画的 tween 句柄。
## 必须留着引用，否则收起时 kill 不掉 —— 两个 tween 抢同一个 scale 会打架，
## 而且展开 tween 的 finished 还会在节点被释放之后访问 self 直接报错。
var _appear_tween: Tween = null

## 是否正在播展开动画（0.2 秒）。
## 这段时间内**强制保护、不响应收起**：环还没长全、相框也还没显示，
## 这时候被别的点击缩回去既突兀，又容易和展开 tween 抢 scale。
var _appearing: bool = false

## 叶绿素道具按钮的节点名（三个主场景 Front/Back/Roof 都叫这个）。
## 锁期间要吞掉落在它身上的点击，所以得能找到它。
const CHLOROPHYLL_BTN_NAME := "ChlorophyllBtn"

## ===== 收起藤蔓的「唯一白名单」=====
##
## 只有点在这几个节点上才会收起（点在它们的子节点上也算，因为用的是矩形判定）。
## 故意写成枚举，不再推导「手上有东西」「格子里有东西」——
## 那种推导的边界会随着新道具、新格子状态一直变，很难说清「到底什么会收」。
## 现在想知道会触发什么，扫一眼这个数组就够了。
##
## 三个主场景各自挂了一份，节点名完全一致：
##   铲子/手套  → MainGame00Base 的 CardSlotRoot/CardSlotContainer/ShovelContainer
##   水壶/肥料/杀虫剂/叶绿素 → Front/Back/Roof 的 GardenToolsUI/ToolsContainer
const COLLAPSE_TRIGGER_NODES := [
	"UIShovel",        # 铲子
	"UIGlove",         # 手套
	"WateringCanBtn",  # 水壶
	"FertilizerBtn",   # 肥料
	"BugSprayBtn",     # 杀虫剂
	"ChlorophyllBtn",  # 叶绿素
]
## 找过的触发节点缓存（节点名 → Control），避免每次点击都全树搜一遍
var _trigger_nodes: Dictionary = {}
## 叶绿素按钮的冻结时长（秒）——和藤蔓的 0.2 秒锁**不是同一个长度**。
## 0.92 = 道具自己的逐帧动画总时长，取自 scenes/garden/09_chlorophyll.tscn 里
## `Animation "ALL_ANIMS" → length = 0.92`（17 帧：前 12 帧每 0.04s，后 5 帧每 0.08s）。
## 也就是说：环 0.2 秒就长完了，但按钮要等整瓶倒完（0.92 秒）才能再点。
## ⚠️ 改了那边的动画长度，这里要跟着改。
const CHLOROPHYLL_BTN_FREEZE_TIME := 0.92
## 按钮冻结到什么时候（毫秒时间戳）。0 表示没在冻结。
var _btn_freeze_until_msec: int = 0

## 收起动画参数：与展开（APPEAR_FROM_SCALE → 目标缩放，APPEAR_DURATION 秒，TRANS_BACK + EASE_OUT）对偶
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
## 问题：环的 z_index 是 4001，而卡槽所在画布游戏中是 layer = -1，
## 所以第一行植物上的环会压在卡槽木板上。
##
## 做法：不降层级（降了就全被植物/僵尸挡住），改成让环「自己少画一块」——
## 像素落在卡槽 / 天气站 / 铲子手套按钮的屏幕矩形里就丢弃，看起来像钻到它们底下。
## 僵尸、植物、卡槽完全不受影响，因为它们的绘制没经过这个材质。
##
## 真正裁像素的是 shaders/my_shader/vine_card_slot_mask.gdshader，
## 这里只负责每帧把 CardSlotVineMask 算好的三块矩形推进材质（值没变就不推）。
##
## 注意：环体和 4 个相框共用同一个 ShaderMaterial（场景里的 SubResource），
## 所以四个相框也会一起被裁 —— 视觉上才是「整串藤蔓都钻到卡槽底下」，
## 不会出现「环没了但相框浮在卡槽上面」的怪画面。

## 需要写入遮罩参数的 Sprite（环体 + 4 个相框）
var _mask_sprites: Array[CanvasItem] = []
## 上一次写进材质的参数，用于跳过重复写入
var _last_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)
var _last_mask_on: bool = false
var _last_weather_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)
## 铲子 / 手套按钮的并集矩形（同为屏幕 UV）。两者都不显示时是全 0，等于不裁
var _last_tool_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)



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
	_update_evolve_visual_state()

# ---------------------------------------------------------------- 展开

## 播放展开动画：从 APPEAR_FROM_SCALE 放到 target_scale，播完显示相框
##
## 为什么这段放在环自己的脚本里，而不是调用方 attach 的时候创建 tween：
##   tween 必须能被 collapse() kill 掉。放在调用方就是个局部变量，
##   收起来的时候前一个展开动画还在跑，两边抢 scale。
func play_appear(target_scale: Vector2) -> void:
	if _appear_tween != null and _appear_tween.is_valid():
		_appear_tween.kill()
	_appearing = true
	## 叶绿素按钮的冻结窗口从这一刻开始计时，长度 0.92s（= 道具动画全长），
	## 比上面这 0.2 秒的展开动画长得多，两者互不影响
	_btn_freeze_until_msec = Time.get_ticks_msec() + int(CHLOROPHYLL_BTN_FREEZE_TIME * 1000.0)
	scale = Vector2(APPEAR_FROM_SCALE, APPEAR_FROM_SCALE)
	_appear_tween = create_tween()
	_appear_tween.tween_property(self, "scale", target_scale, APPEAR_DURATION)
	_appear_tween.set_ease(Tween.EASE_OUT)
	_appear_tween.set_trans(Tween.TRANS_BACK)
	_appear_tween.finished.connect(_on_appear_finished)

func _on_appear_finished() -> void:
	_appearing = false
	## 万一真被收了（比如外部直接调 collapse 绕过了锁），相框就不显示
	if _collapsing:
		return
	set_badges_visible(true)

## 统一开关四个相框（连同各自的 Button）。
## Button 必须跟着一起开关，否则相框藏了悬停区还在，鼠标移过去光标照样变手型。
func set_badges_visible(v: bool) -> void:
	for child in get_children():
		if not child.name.begins_with(BADGE_NAME_PREFIX):
			continue
		child.visible = v
		var hit := child.get_node_or_null(BADGE_HIT_NODE)
		if hit != null:
			hit.visible = v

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
		if badge == null or not (badge.material is ShaderMaterial):
			continue
		_mask_sprites.append(badge)
		## 递归收集相框下的所有可绘制节点（植物 BadgeShowPlant 的 body 下的 Sprite2D/AnimatedSprite2D 等）
		## 给它们共享相框的同一个 ShaderMaterial 实例，这样遮罩也能裁到相框里的植物
		var shared_mat: ShaderMaterial = badge.material
		for sub in badge.find_children("*", "", true, false):
			if not (sub is Sprite2D) and not (sub is AnimatedSprite2D):
				continue
			var ci := sub as CanvasItem
			if ci == null:
				continue
			if ci.material == null or not (ci.material is ShaderMaterial):
				ci.material = shared_mat
			_mask_sprites.append(ci)


## 公开方法：动态添加植物/条带后调用，重新收集需要应用遮罩的 Sprite
## （_ready 时植物还没创建，必须在植物 add_child 后再调一次）
func refresh_mask_sprites() -> void:
	_collect_mask_sprites()
	## 强制下次 _update_mask 重写 shader 参数（因为 _mask_sprites 变了）
	_last_mask_uv = Vector4(-1e9, -1e9, -1e9, -1e9)
	_last_weather_mask_uv = Vector4(-1e9, -1e9, -1e9, -1e9)
	_last_tool_mask_uv = Vector4(-1e9, -1e9, -1e9, -1e9)
	_last_mask_on = not _last_mask_on


func _update_mask() -> void:
	if _mask_sprites.is_empty():
		return
	var on: bool = CardSlotVineMask.mask_on
	var uv: Vector4 = CardSlotVineMask.mask_uv
	var weather_uv: Vector4 = CardSlotVineMask.weather_mask_uv
	var tool_uv: Vector4 = CardSlotVineMask.tool_mask_uv
	## 值没变就跳过：稳定状态下这里每帧只做一次比较，零 shader 写入
	if on == _last_mask_on and (not on or (uv == _last_mask_uv
			and weather_uv == _last_weather_mask_uv and tool_uv == _last_tool_mask_uv)):
		return
	_last_mask_on = on
	_last_mask_uv = uv
	_last_weather_mask_uv = weather_uv
	_last_tool_mask_uv = tool_uv
	## 倒序遍历，遇到已释放的节点就从数组里移除（植物进化替换时旧植物会被 queue_free）
	for i in range(_mask_sprites.size() - 1, -1, -1):
		var sp := _mask_sprites[i]
		if not is_instance_valid(sp):
			_mask_sprites.remove_at(i)
			continue
		var mat := sp.material as ShaderMaterial
		if mat == null:
			continue
		mat.set_shader_parameter("mask_enabled", on)
		if on:
			mat.set_shader_parameter("mask_rect_uv", uv)
			mat.set_shader_parameter("weather_rect_uv", weather_uv)
			mat.set_shader_parameter("tool_rect_uv", tool_uv)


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

## 鼠标是否压在进化按钮相框上
## evolve_type: Fire = 12点（辣椒）、Ice = 3点（寒冰菇）、Water = 6点（琼浆玉露）
func _is_mouse_over_evolve_badge(evolve_type: int) -> bool:
	if _is_in_card_slot_mask():
		return false
	var badge_name := _evolve_badge_name(evolve_type)
	if badge_name == "":
		return false
	var badge := get_node_or_null(badge_name)
	if badge == null:
		return false
	return _is_in_badge_hit_area(badge)

## 进化类型 → 相框节点名
## 6 点框、电框在「没有对应进化」的植物上会被 ChlorophyllVineRing 整个删掉，
## get_node_or_null 返回 null，命中判定自然就是 false
func _evolve_badge_name(evolve_type: int) -> String:
	match evolve_type:
		ChlorophyllVineRing.E_EvolveType.Fire:
			return "相框_12点"
		ChlorophyllVineRing.E_EvolveType.Ice:
			return "相框_3点"
		ChlorophyllVineRing.E_EvolveType.Water:
			return "相框_6点"
		ChlorophyllVineRing.E_EvolveType.Electric:
			return "相框_电"
	return ""

## 更新进化按钮的视觉状态：阳光不足时植物变灰、条带字体变红
## 只在状态变化时才更新，避免每帧都设材质/颜色
func _update_evolve_visual_state() -> void:
	var plant := get_parent() as Plant000Base
	if plant == null or not is_instance_valid(plant):
		return
	var config := ChlorophyllVineRing.get_evolve_config(plant.plant_type)
	if config.is_empty():
		return
	var current_sun := ChlorophyllVineRing.get_current_sun()
	## 12点相框（辣椒，火焰进化）
	_set_badge_insufficient_state("相框_12点", current_sun < int(config.get("fire_cost", 0)))
	## 3点相框（寒冰菇，寒冰进化）
	_set_badge_insufficient_state("相框_3点", current_sun < int(config.get("ice_cost", 0)))
	## 6点相框（琼浆玉露，水进化）——只有配了 water_cost 的植物才有这个框
	if config.has("water_cost"):
		_set_badge_insufficient_state("相框_6点", current_sun < int(config["water_cost"]))
	## 电相框（脉冲黄桃，电进化）——同样按配置决定存不存在
	if config.has("electric_cost"):
		_set_badge_insufficient_state("相框_电", current_sun < int(config["electric_cost"]))

## 设置单个相框的「阳光不足」视觉状态
## insufficient=true: 植物变灰（模仿者材质）、条带字体变红
## insufficient=false: 恢复正常
func _set_badge_insufficient_state(badge_name: String, insufficient: bool) -> void:
	## 状态没变化就跳过，避免每帧都设材质/颜色
	if _last_insufficient_state.get(badge_name, false) == insufficient:
		return
	_last_insufficient_state[badge_name] = insufficient

	var badge := get_node_or_null(badge_name)
	if badge == null:
		return

	## ① 相框里的展示植物：变灰 / 恢复
	var show_plant := badge.get_node_or_null("BadgeShowPlant") as Plant000Base
	if show_plant != null and show_plant.body != null:
		if insufficient:
			## 效仿模仿者：给 body 设 imitater 材质
			show_plant.body.imitater_update_material()
		else:
			## 恢复正常材质：展示植物是 IsShow 类型，原本没有特殊材质，设回 null
			show_plant.body.material = null

	## ② 条带字体：变红 / 恢复深棕
	var strip := badge.get_node_or_null("SunCost")
	if strip != null and strip.has_method("set_text_color"):
		if insufficient:
			strip.set_text_color(ChlorophyllVineRing.INSUFFICIENT_TEXT_COLOR)
		else:
			strip.set_text_color(ChlorophyllVineRing.NORMAL_TEXT_COLOR)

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
## 收起条件就是一张白名单（COLLAPSE_TRIGGER_NODES），一共三种：
##   1. 点叉号（9 点方向那个相框）→ 收起，并吃掉这次点击，别漏到下面的格子上
##   2. 点选卡槽里的卡片
##   3. 点道具按钮：铲子 / 手套 / 水壶 / 肥料 / 杀虫剂 / 叶绿素
## 其余一切 —— 草坪格子（植物、墓碑、弹坑）、空地、屏幕空白、阳光、金币 —— 都不收。
##
## 两个「锁」长度不同，别混：
##   藤蔓展开锁 APPEAR_DURATION = 0.2s  → 环长完就解除
##   叶绿素按钮冻结 CHLOROPHYLL_BTN_FREEZE_TIME = 0.92s → 道具动画整瓶倒完才解除
## 冻结期间点叶绿素按钮，点击被吞（拿不起来、也不收环）；
## 冻结结束后再点叶绿素按钮就是正常行为（拿起叶绿素 + 收起藤蔓）。
func _input(event: InputEvent) -> void:
	if _collapsing:
		return
	var mb := event as InputEventMouseButton
	var is_left_press: bool = mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	## 🔒 叶绿素按钮的冻结窗口（0.92 秒，比藤蔓自己的 0.2 秒锁长）：
	## 这段时间里点它，这次点击直接吞掉 —— 既拿不起叶绿素，也不会让环收起。
	## 为什么要吞：喂完叶绿素后整瓶还在往下滴，这期间再点一次多半是手快连点了，
	## 让它生效只会让人手上莫名其妙多一支，还得再点一次取消。
	## 注意要放在 _appearing 判断**之前**：按钮的冻结比展开动画结束得晚。
	if is_left_press and _is_chlorophyll_btn_frozen() and _is_mouse_over_chlorophyll_btn():
		get_viewport().set_input_as_handled()
		return
	## 🔒 展开动画期间强制保护：这 0.2 秒里点什么都不收，
	## 连叉号都不判（相框这时候本来也还没显示，点不到）
	if _appearing:
		return
	## 出生那一帧的点击不算：喂叶绿素本身就是一次点击，
	## 不加这层保护会出现「刚展开就立刻收起」
	if Engine.get_process_frames() <= _spawn_frame:
		return
	if not is_left_press:
		return
	if _is_mouse_over_close():
		## 必须消费掉：否则同一个点击还会落到底下格子的 Button 上，
		## 表现就是「藤蔓收起了，顺手把格子也点了一下」
		get_viewport().set_input_as_handled()
		get_tree().call_group(GROUP_NAME, "collapse")
		return
	## 点击12点相框（辣椒）→ 火焰进化
	if _is_mouse_over_evolve_badge(ChlorophyllVineRing.E_EvolveType.Fire):
		get_viewport().set_input_as_handled()
		var plant_fire := get_parent() as Plant000Base
		if plant_fire != null:
			ChlorophyllVineRing.evolve_plant(plant_fire, ChlorophyllVineRing.E_EvolveType.Fire)
		return
	## 点击3点相框（寒冰菇）→ 寒冰进化
	if _is_mouse_over_evolve_badge(ChlorophyllVineRing.E_EvolveType.Ice):
		get_viewport().set_input_as_handled()
		var plant_ice := get_parent() as Plant000Base
		if plant_ice != null:
			ChlorophyllVineRing.evolve_plant(plant_ice, ChlorophyllVineRing.E_EvolveType.Ice)
		return
	## 点击6点相框（琼浆玉露）→ 水进化（豌豆射手 → 水豌豆）
	if _is_mouse_over_evolve_badge(ChlorophyllVineRing.E_EvolveType.Water):
		get_viewport().set_input_as_handled()
		var plant_water := get_parent() as Plant000Base
		if plant_water != null:
			ChlorophyllVineRing.evolve_plant(plant_water, ChlorophyllVineRing.E_EvolveType.Water)
		return
	## 点击电相框（脉冲黄桃）→ 电进化（豌豆射手 → 电能豌豆）
	if _is_mouse_over_evolve_badge(ChlorophyllVineRing.E_EvolveType.Electric):
		get_viewport().set_input_as_handled()
		var plant_electric := get_parent() as Plant000Base
		if plant_electric != null:
			ChlorophyllVineRing.evolve_plant(plant_electric, ChlorophyllVineRing.E_EvolveType.Electric)
		return
	## 不在白名单里就不收（草坪格子、空地、阳光、金币都走这里）
	if not _is_click_on_trigger():
		return
	## 用 call_group 而不是 collapse()：同一时刻可能有多株植物都挂着环，
	## 点一次别的东西应该把它们一起收掉，而不是只收当前这一株
	get_tree().call_group(GROUP_NAME, "collapse")

## 叶绿素按钮现在还处在冻结窗口里吗（从环开始展开那一刻算起 0.92 秒）
## 用毫秒时间戳比较，不另外挂 Timer / tween：这个判断每帧最多被点一次，
## 一个整数比较比多一个节点便宜，也不会在环被 free 时留下未触发的回调。
func _is_chlorophyll_btn_frozen() -> bool:
	return _btn_freeze_until_msec > 0 and Time.get_ticks_msec() < _btn_freeze_until_msec

## 鼠标是不是压在「叶绿素道具按钮」上（锁期间要用它决定吞不吞点击）
func _is_mouse_over_chlorophyll_btn() -> bool:
	return _is_mouse_over_trigger_node(CHLOROPHYLL_BTN_NAME)

# ---------------------------------------------------------------- 收起触发白名单

## 这次点击是不是落在白名单里的东西上
## （叉号也是白名单的一项，但它在 _input 里先单独处理了 —— 因为要额外消费掉事件）
func _is_click_on_trigger() -> bool:
	## 1. 选卡槽里的卡片（这个标志由 canvas_layer_card_slot.gd 的
	##    mouse_entered/exited 维护，比自己去卡片上算矩形稳）
	if Global.is_mouse_on_card_slot:
		return true
	## 2. 道具按钮白名单
	for node_name in COLLAPSE_TRIGGER_NODES:
		if _is_mouse_over_trigger_node(node_name):
			return true
	return false

## 鼠标是不是压在这个名字的触发节点上
##
## 为什么自己算矩形、不用 gui_get_hovered_control()：
##   _input 阶段 GUI 的 hover 状态不保证已经刷新（鼠标没动过时可能是旧值），
##   而这里必须确定 —— 判错的结果就是「该收的没收」或「把别的点击当成收起」。
func _is_mouse_over_trigger_node(node_name: String) -> bool:
	var ctrl := _get_trigger_node(node_name)
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	## 按钮隐藏时（例如工具 UI 只在特定关卡打开）它本来也点不到，
	## 这里一起排除，避免拿残留矩形误判
	if not ctrl.is_visible_in_tree():
		return false
	## 两边都用节点自己所在 canvas 的坐标：
	## CanvasLayer 带变换时，get_viewport().get_mouse_position() 会和 get_global_rect() 错开，
	## get_global_mouse_position() 才是同一套坐标系
	return ctrl.get_global_rect().has_point(ctrl.get_global_mouse_position())

## 按名字取触发节点（带缓存）
##
## 为什么用 find_child 而不是写死路径：三个主场景（Front/Back/Roof）各挂一份 UI，
##   节点名一样但整套 UI 的父级层级不同，按名字找最稳。
## 为什么 owned = false：这些节点属于被实例化的子场景，owner 不是当前场景根，
##   用默认的 true 永远搜不到（整段判定会静默失效）。
func _get_trigger_node(node_name: String) -> Control:
	var cached: Control = _trigger_nodes.get(node_name)
	if cached != null and is_instance_valid(cached):
		return cached
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	var found := scene.find_child(node_name, true, false) as Control
	if found != null:
		_trigger_nodes[node_name] = found
	return found

## 收起藤蔓：反向播放展开动画，播完销毁自己
## 方向对偶（展开是 0.1 → 0.8，先长环后面相框）：
##   收起 = 先收相框，再把环缩回 0.1，缓动从 EASE_OUT 换成 EASE_IN，回弹方向相反
func collapse() -> void:
	## 🔒 展开动画期间强制保护：环还没长全、相框也没显示，
	## 这时候点任何东西都不收 —— 让 0.2 秒动画完整播完
	if _appearing:
		return
	if _collapsing:
		return
	_collapsing = true
	## 兜底：正常情况下 _appearing 已经把收起挡住了，这里再 kill 一次，
	## 防止将来有人绕过锁直接调 collapse 导致两个 tween 抢 scale
	if _appear_tween != null and _appear_tween.is_valid():
		_appear_tween.kill()
	set_badges_visible(false)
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
	## 环自己的亮度定了，顺手把相框里展示植物的补偿值也刷新一次
	_update_badge_content_tint()

## 给相框里的展示植物 / 阳光条带补反向 modulate，抵消掉环的提亮
##
## 推导（一步步来，别漏乘）：
##   modulate 是逐层相乘的，最终亮度 = 宿主植物 × 环 × 相框 × 内容
##   环的 modulate = _base_modulate / 宿主植物 modulate（上面那段算式）
##   ⇒ 宿主植物 × 环 = _base_modulate（**恒定**，宿主怎么变都被环除掉了）
##   ⇒ 内容只要乘一个固定的 1 / _base_modulate，最终就是恒定的 1.0（原始配色）
##
## 所以这里不需要看 parent_modulate —— 施肥放大招时宿主变成 1.5，
## 环会同步降到 1.3/1.5 抵消掉，内容的补偿值一点都不用动。
## 这也和环本身「亮度不随宿主变化」的设计保持了一致。
##
## ⚠️ 只补偿「内容的根」：条带是单个自绘 Node2D，只设它自己的 modulate 就够了；
##    两边都设就变成 0.7692² 了，条带和字会明显发暗。
##
## ⚠️ 依赖前提：展示植物和条带是在 attach_to_plant 里同步挂上的，早于本节点第一次 _process，
##    所以第一次走到这里时相框里肯定已经有这两个节点了。
func _update_badge_content_tint() -> void:
	var target: Color = Color.WHITE
	if BADGE_PLANT_TRUE_COLOR:
		target = Color(
			1.0 / maxf(_base_modulate.r, 0.0001),
			1.0 / maxf(_base_modulate.g, 0.0001),
			1.0 / maxf(_base_modulate.b, 0.0001),
			1.0,
		)
	for child in get_children():
		if not child.name.begins_with(BADGE_NAME_PREFIX):
			continue
		for node_name in [BADGE_PLANT_NODE, BADGE_COST_STRIP_NODE]:
			var item := child.get_node_or_null(node_name) as CanvasItem
			if item != null and not item.modulate.is_equal_approx(target):
				item.modulate = target
