extends Node2D
class_name LotusVortex

## 藕花仙子大招（佛光水球）命中僵尸时，在它脚下涌出的水漩涡
##
## ⚠️ 当前**只有美术**：出现 → 自转 → 淡出 → 自毁。
##    伤害 / 挂水 / 吸附 / 减速这些实际效果一律还没做，等美术定稿再接。
##
## ── 结构 ──
##   根 Node2D   ：只负责定位（等于僵尸脚下，由生成方赋 global_position），**不缩放**；
##   子 Sprite2D ：负责尺寸缩放 + 自转 + 贴图偏移。
## 🔴 缩放必须放在 Sprite 上，不能放在根节点：根节点一缩，子节点 position 也会跟着被缩，
##    `sprite_offset` 就不再是屏幕像素（父 scale 0.31 时，写 -30 实际只上移 -9.4）。
##
## 贴图：assets/reanim/LotusFairy/vortex.png（512²，源图为 2048²，已降采样）

## 最终显示直径（px）。俯视图，等比缩放，不压扁。
## 参考：一格宽约 76px，一行高约 96px。240 ≈ 3.2 格宽。
@export var display_diameter: float = 240.0

## 贴图相对僵尸脚底的偏移（px，负 = 上）。**屏幕像素口径**，不受尺寸和入场缩放影响。
@export var sprite_offset: Vector2 = Vector2(0.0, -35.0)

## 停留多久开始淡出（秒）。0 = 永不淡出（调试用，会一直留在场上）
## 总时长 = birth_time(0.14) + life_time(4.51) + fade_out_time(0.35) = 5.0s
@export var life_time: float = 4.51
## 淡出时长（秒）
@export var fade_out_time: float = 0.35

## 入场：从 display_diameter 的多少倍开始涨到 1.0（1.0 = 不做缩放动画）
@export var birth_scale: float = 0.72
## 入场时长（秒），同时也是淡入时长
@export var birth_time: float = 0.14

## 自转一整圈需要多少秒（正数 = 顺时针，负数 = 逆时针）。0 = 不转
## 当前 -2.0 = 逆时针、每秒 180°（一圈 2 秒）
@export var spin_period: float = -2.0

@export_group("浪花涟漪")
## 第二层（涟漪）的起始透明度。主漩涡不透明地盖在它上面，平时看不出两层
@export var ripple_alpha: float = 1.0
## 每一波扩张结束时的透明度（从 ripple_alpha 降到这个值）
## 0 = 扩张走完就淡干净（默认）。填 0.5 这类中间值时会由收尾段接着收到 0
@export var ripple_alpha_end: float = 0.0
## 透明度下降用的缓动曲线。**故意和尺寸那条反着来**：
##   尺寸 CUBIC + EASE_OUT（先快后慢，推力衰减）
##   → 透明度 CUBIC + EASE_IN（先慢后快，前面几乎不掉、末尾迅速消散）
## 效果：浪花推出去时环还很实，等轮廓快要伸到最大了才一口气化开。
## 嫌末尾太突然就换成 TRANS_QUAD / TRANS_SINE + EASE_IN（坡度更缓）。
@export var ripple_alpha_trans: Tween.TransitionType = Tween.TRANS_CUBIC
@export var ripple_alpha_ease: Tween.EaseType = Tween.EASE_IN
## 每一波从基准尺寸放大到多少倍（1.25 = 涨到 125%）
@export var ripple_scale_mul: float = 1.25
## 单波扩张持续多久（秒）。⚠️ 必须小于 ripple_interval，否则两波会叠在一起
@export var ripple_duration: float = 0.8
## 相邻两波的间隔（秒）
@export var ripple_interval: float = 1.0
## 第一波在**停留期开始**之后多久出现（秒）。
## 停留期从 birth_time(0.14) 起算，0.01 → 绝对时刻 0.15s（入场一结束就推第一波）
@export var ripple_first_delay: float = 0.01
## 一共脉冲几波。5 波 → 0.15 / 1.15 / 2.15 / 3.15 / 4.15s
@export var ripple_count: int = 5

@export_group("大招持续伤害")
## 每次判定的伤害（水系）。
## 5 次 × 80 = 400，是对「站在漩涡里没被直击的僵尸」的补偿性打击。
@export var tick_damage: int = 80
## 一共判定几次。5 → 和 5 波涟漪脉冲一一对应
@export var tick_count: int = 5
## 第一次判定在生成后多久（秒）。
## 0.15 = 入场（0.14）刚结束那一帧，**刻意和第一波涟漪的 0.15s 对齐**
@export var tick_first_delay: float = 0.15
## 相邻两次判定的间隔（秒）。和 `ripple_interval` 同值，所以每次判定都踩着涟漪起跳
@export var tick_interval: float = 1.0
## 判定矩形（中心 = 本节点位置 + `tick_area_offset`）。
## 由子弹的 `wet_area_size` 写入，保证和命中瞬间那次挂水、以及调试框同口径。
## 294 × 287 = 3 格宽 + 左右各 33、3 行高 —— **这一套就是真实判定范围**，
## 早期这里写的是 228×285，而调试框靠纯画面偏移看起来更大，导致「进了框不被拉」。
@export var tick_area_size: Vector2 = Vector2(294.0, 287.0)
## 判定矩形中心相对本节点（= 僵尸脚底）的偏移。屏幕 y 向下，-38 = 上移 38px。
## 跟着漩涡贴图走：贴图自己 `sprite_offset` 上移 35px，判定中心对齐到视觉圆心，
## 否则「框/判定」看着比漩涡低半截。由子弹的 `wet_area_offset` 写入。
@export var tick_area_offset: Vector2 = Vector2(0.0, -38.0)
## 每次判定顺带把水挂上多少秒（由子弹的 `wet_time` 写入）
@export var tick_wet_time: float = 8.0

@export_group("减速领域")
## 实时减速：同一个矩形内**每帧**刷新，开框时就在里面的、后来走进来的都吃。
## 只借寒冰豌豆的**倍率**（0.5 倍），漩涡本身不带冰系副作用。
## 这是物理领域：走出矩形、或漩涡消失，减速立刻结束。
@export var slow_enabled: bool = true
## 兜底时长（秒）。正常出圈 / 漩涡销毁都会立刻还原速度，
## 这个只在漩涡被异常移除（没走 `_exit_tree`）时防僵尸永久减速。
@export var slow_time: float = 0.5

@export_group("聚怪牵引")
## 框内僵尸沿**直线**被拉向矩形几何中心（= 本节点位置）的速度，px/s。0 = 不拉
## ⚠️ 这是**一次性移交**：一旦起了头，哪怕漩涡中途消失，僵尸也会把剩下的路走到中心。
##    不能半路停 —— 停下来的僵尸会卡在两行之间，射手/投手按行找不到它。
@export var pull_speed: float = 60.0
## 离中心多近就不再启动牵引（px）。留一点死区，否则僵尸在中心附近微抖会被反复拉起
@export var pull_stop_distance: float = 6.0
## 被卷进去的僵尸绕中心转几圈再沉进去。0 = 直线走。
## 🔴 方向**跟着自转走**（由 `spin_period` 推），不用单独配：
##    以后把转速改成顺时针，僵尸也自动顺时针被卷进去，不会出现"水顺时针转、人逆时针飘"。
@export var pull_swirl_turns: float = 1.0

## 伤害来源（统计面板归因到哪株植物），由子弹写入
var tick_damage_source: StringName = &""
## 可命中的僵尸状态位（1=正常、2=跳跃…），由子弹的 can_attack_zombie_status 写入
var tick_attack_mask: int = 1
## 几何中心所在的行（= 生成时被大招球打中那只僵尸的 lane），由子弹写入。
##
## 🔴 牵引一旦开始，被拖动的僵尸就**改判成这一行**，不再算原来那一行。
##    不改的话：它视觉上挤在第 3 行、`lane` 还写着第 2 行 →
##    第 3 行的射手看不见它，水球却能借这个旧行号一路弹到第 1 行。
## ⚠️ -1 = 不改行（只有绕过 `_spawn_ultimate_vortex` 手动 new 出来的漩涡才会这样）
var pull_center_lane: int = -1
## 已经结算到第几次判定（0 = 一次都还没打）
var _tick_index: int = 0
## 上一帧被本漩涡减速的僵尸（僵尸 → true），用来判断谁走出了矩形
var _slowed: Dictionary = {}

@onready var sprite: Sprite2D = $Vortex
## 涟漪层：同贴图、同尺寸、同转速，树序在 Vortex 之前 → 渲染在它下面
@onready var ripple: Sprite2D = $Ripple

# ============================ 卡槽遮罩 ============================
##
## 问题：漩涡挂在 CanvasLayerEffect(layer 30)、z = lane*50+5，而选卡槽所在画布
## 游戏中是 layer = -1 —— 于是刷在左边几列草坪上的漩涡会盖住卡槽木板。
##
## 做法：照抄叶绿素藤蔓环那一套，**不降层级**（降了就会被植物/僵尸/前景草挡住），
## 改成让漩涡「自己少画一块」：像素落进卡槽屏幕矩形就丢弃，看起来像钻到卡槽底下。
## 真正裁像素的是 shaders/my_shader/vine_card_slot_mask.gdshader（复用，不另写），
## 这里只负责每帧把 CardSlotVineMask 算好的矩形推进材质（值没变就不推）。
##
## 为什么复用藤蔓的 shader 而不新建：它的 judging 完全基于 SCREEN_UV，
## 与「谁在被裁」无关 —— 卡槽和天气站两块矩形都是全局屏幕坐标，
## 对藤蔓成立对漩涡同样成立。
@export var mask_by_card_slot: bool = true

## 需要写入遮罩参数的材质（Vortex + Ripple 共用同一个 SubResource 实例，
## 但这里仍按节点逐个收集，日后有人拆成两个材质也不会漏）
var _mask_materials: Array[ShaderMaterial] = []
var _last_mask_on: bool = false
var _last_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)
var _last_weather_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)
var _last_tool_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)

var _elapsed: float = 0.0
## 由 display_diameter 和贴图尺寸算出的基础缩放（只在 _ready 算一次）
var _base_scale: float = 1.0
## 涟漪自己的基准缩放：两张贴图分辨率不一样时也能对上同一个 display_diameter
var _ripple_base_scale: float = 1.0


func _ready() -> void:
	if not is_instance_valid(sprite):
		return
	var tex: Texture2D = sprite.texture
	if tex != null:
		var s: Vector2 = tex.get_size()
		var longest: float = maxf(s.x, s.y)
		if longest > 0.0:
			## 等比：用最长边作分母，方形贴图就是 display_diameter / 边长
			_base_scale = display_diameter / longest
	## 偏移直接吃像素：缩放挂在 Sprite 自己身上，不会把它一起缩掉
	sprite.position = sprite_offset
	## 第 0 帧就摆好：生成瞬间如果还是默认 scale 1.0，会先闪一下满尺寸的原图
	_refresh(0.0)
	_init_ripple()
	_collect_mask_materials()
	_update_card_slot_mask()


## 收集两个 Sprite 上的 ShaderMaterial（场景里是同一个 SubResource，写一次两边都生效）
func _collect_mask_materials() -> void:
	_mask_materials.clear()
	for n in [sprite, ripple]:
		var ci := n as CanvasItem
		if ci == null:
			continue
		var mat := ci.material as ShaderMaterial
		if mat == null or _mask_materials.has(mat):
			continue
		_mask_materials.append(mat)


## 每帧把卡槽 / 天气站的屏幕矩形推进材质。值没变就跳过，稳定时这里是零开销
func _update_card_slot_mask() -> void:
	if not mask_by_card_slot or _mask_materials.is_empty():
		return
	var on: bool = CardSlotVineMask.mask_on
	var uv: Vector4 = CardSlotVineMask.mask_uv
	var weather_uv: Vector4 = CardSlotVineMask.weather_mask_uv
	var tool_uv: Vector4 = CardSlotVineMask.tool_mask_uv
	if on == _last_mask_on and (not on or (uv == _last_mask_uv
			and weather_uv == _last_weather_mask_uv and tool_uv == _last_tool_mask_uv)):
		return
	_last_mask_on = on
	_last_mask_uv = uv
	_last_weather_mask_uv = weather_uv
	_last_tool_mask_uv = tool_uv
	for mat in _mask_materials:
		if not is_instance_valid(mat):
			continue
		mat.set_shader_parameter("mask_enabled", on)
		if on:
			mat.set_shader_parameter("mask_rect_uv", uv)
			mat.set_shader_parameter("weather_rect_uv", weather_uv)
			mat.set_shader_parameter("tool_rect_uv", tool_uv)


## 涟漪层初始化：尺寸/偏移/转速与主漩涡完全一致，起始全透明，
## 之后由一条预排好的 Tween 在停留期内每隔 ripple_interval 脉冲一次
func _init_ripple() -> void:
	if not is_instance_valid(ripple):
		return
	## 涟漪用的是另一张贴图（pulse_vortex.png），分辨率可能和主漩涡不同，
	## 所以按自己的最长边单独算一次缩放，保证两者初始直径都是 display_diameter
	_ripple_base_scale = _base_scale
	var tex: Texture2D = ripple.texture
	if tex != null:
		var longest: float = maxf(tex.get_size().x, tex.get_size().y)
		if longest > 0.0:
			_ripple_base_scale = display_diameter / longest
	ripple.position = sprite_offset
	ripple.scale = Vector2.ONE * _ripple_base_scale
	## 先隐掉：第一波在 1.14s 才出现，在那之前它不能露出来
	ripple.modulate.a = 0.0
	ripple.rotation = sprite.rotation
	_build_ripple_tween()


## 把 5 波脉冲排进一条 Tween
##
## 每一波分两段：
##   ① 扩张段（ripple_duration）：尺寸 1.0 → ripple_scale_mul，透明度 ripple_alpha → ripple_alpha_end
##   ② 收尾段（剩下的间隔）：尺寸不动，透明度 ripple_alpha_end → 0
## ② 是必需的：只做 ① 的话，每波结束会留一个 1.3 倍、50% 的影子静止半个间隔，
## 下一波再瞬间跳回 1.0 倍，看起来就是"卡一下再闪一下"。
##
## 🔴 每一波都先把 scale 重置回基准尺寸再放大，不能在上一次的 1.2 倍上继续乘 ——
##    那样 5 波会累到 1.3^5 ≈ 3.7 倍，直接超出三格。
##    重置那一帧之所以不突兀：此时图层与主漩涡等大，而不透明的主漩涡正好盖在它上面。
func _build_ripple_tween() -> void:
	if not is_instance_valid(ripple) or ripple_count <= 0:
		return
	var base: Vector2 = Vector2.ONE * _ripple_base_scale
	## 扩张走完之后剩下的空档（收尾段用）
	var gap: float = maxf(ripple_interval - ripple_duration, 0.0)
	var tw: Tween = create_tween()
	## 第一波：等完入场 + ripple_first_delay（默认 0.14 + 0.01 = 0.15s）
	tw.tween_interval(birth_time + ripple_first_delay)
	for i in ripple_count:
		tw.tween_property(ripple, "scale", base, 0.0)
		tw.tween_property(ripple, "modulate:a", ripple_alpha, 0.0)
		## ① 扩张：ease-out（先冲出去、再慢慢停）比线性更像水被推出去
		tw.tween_property(ripple, "scale", base * ripple_scale_mul, ripple_duration) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		## 透明度走反向曲线（EASE_IN）：扩张大半程都还保持实体，
		## 等尺寸快推到最大了才快速消散 —— 两头节奏互补，不会一边涨一边已经看不见
		tw.parallel().tween_property(ripple, "modulate:a", ripple_alpha_end, ripple_duration) \
			.set_trans(ripple_alpha_trans).set_ease(ripple_alpha_ease)
		## ② 收尾：把残余淡干净，填满到下一波开始
		if gap > 0.0:
			tw.tween_property(ripple, "modulate:a", 0.0, gap) \
				.set_trans(ripple_alpha_trans).set_ease(ripple_alpha_ease)


func _process(delta: float) -> void:
	_elapsed += delta
	_update_card_slot_mask()
	## 先结算伤害判定再判死亡：最后一刻（4.15s）虽然离销毁还早，
	## 但这个顺序不能反 —— 以后把判定加长到 5.0s 时，反过来就会被那一帧吞掉
	_run_damage_ticks(_elapsed)
	## 减速 + 牵引放在伤害之后：这一帧刚被打死的僵尸不用再处理
	_apply_vortex_field()
	if not _refresh(_elapsed):
		queue_free()


## 到点就打：把「0.15 / 1.15 / 2.15 / 3.15 / 4.15 秒」这几拍一次性补齐
##
## 用 while 而不是等值判断：万一某帧卡顿让 t 直接跨过判定点（比如 2.13 → 2.18），
## 等值判断会漏掉那一次；while 会把跨过去的判定全部补上，绝不会少打。
func _run_damage_ticks(t: float) -> void:
	if tick_count <= 0:
		return
	while _tick_index < tick_count and t >= tick_first_delay + float(_tick_index) * tick_interval:
		_tick_index += 1
		_apply_tick_damage()


## 一次判定：矩形内所有活着的僵尸吃 `tick_damage` 水系伤害 + 刷新挂水
##
## 判定点和命中瞬间那次挂水（子弹的 `_wet_around`）完全同口径：
## 用**僵尸节点原点**（= 脚底那个点）比 x / y，所以不受身高、受击框 -7 偏移影响，
## 也不需要算行号 —— 矩形本来就是按「几格宽 × 几行高」定的。
##
## 🔴 走 Penetration：手持防具的僵尸（铁门/报纸/梯子）防具和本体各吃一份，
##    飘字仍只有一份（Hp 组件里 shown_damage 会钳住）。
func _apply_tick_damage() -> void:
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return
	var center: Vector2 = global_position + tick_area_offset
	var half: Vector2 = tick_area_size * 0.5
	var prev_source: StringName = Global.push_damage_source(tick_damage_source)
	for z: Zombie000Base in game.zombie_manager.all_zombies_1d:
		if not _can_affect(z) or not _in_tick_area(z, center, half):
			continue
		z.be_attacked_bullet(tick_damage, Global.AttackMode.Penetration, true, true,
			Global.E_DamageElement.Water)
		z.be_wet(tick_wet_time)
	Global.pop_damage_source(prev_source)


## 漩涡力场：一次遍历同时做「减速」和「向心牵引」，省一遍全场扫描。
## 减速是**物理领域** —— 每一帧重建名单，出圈的当场失速。
## 牵引则是**一次性移交** —— 见下面的注释，交给僵尸自己走完。
## 不写 `_hit_round`、不挂水、不变色。
func _apply_vortex_field() -> void:
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		## 战场没了（关卡结束/切场景）：把登记摘干净，别让僵尸带着减速进下一关
		_clear_all_slow()
		return
	if not slow_enabled and pull_speed <= 0.0:
		_clear_all_slow()
		return
	var center: Vector2 = global_position + tick_area_offset
	var half: Vector2 = tick_area_size * 0.5
	var still: Dictionary = {}
	for z: Zombie000Base in game.zombie_manager.all_zombies_1d:
		if not is_instance_valid(z) or not _in_tick_area(z, center, half):
			continue
		if slow_enabled and _can_affect(z):
			still[z] = true
			z.be_vortex_slow(self, slow_time)
		if pull_speed > 0.0 and z.can_be_vortex_pulled_to_lane(pull_center_lane):
			## 🔴 牵引是**交给僵尸自己走完**的，不是每帧推一步：
			##    本漩涡只负责「起个头」，之后哪怕漩涡在中途消失，僵尸也会把剩下的路走到中心。
			##    否则半路漩涡一没，僵尸就停在两行之间（y 只走了一半），lane 却还是原行 ——
			##    射手/投手按行找不到它，直接卡死。
			## 最后一个参数是「卷到位算哪一行」：位置一动，行号就得跟着改，
			## 否则会出「水球隔行乱跳」和「植物无视僵尸」两个 bug（详见 Zombie000Base._vortex_set_lane）。
			##
			## ⚠️ 终点仍用 `global_position`（脚底），**不是判定中心 `center`**：
			##    判定框为了对齐漩涡贴图上移了 38px，但「僵尸沉到哪个点」是另一件事，
			##    换成 center 会让它整体再往上飘 38px、换行观感跟着变。本次只扩范围，不动落点。
			z.be_vortex_pulled(global_position, pull_speed, pull_stop_distance,
				pull_swirl_turns, _pull_swirl_dir(), pull_center_lane)
	if slow_enabled:
		## 这一帧不在圈里的（走出去了 / 死了 / 被移出战场）立刻解速
		for z in _slowed:
			if still.has(z):
				continue
			if is_instance_valid(z):
				z.clear_vortex_slow(self)
		## 用本帧名单替换，顺手把已销毁的僵尸从登记表里清掉
		_slowed = still


## 螺旋牵引的旋向 = 自转方向。
##
## `_refresh()` 里写的是 `sprite.rotation = TAU * t / spin_period`：
## spin_period 为负 → rotation 递减 → 屏幕坐标（y 向下）里是**视觉逆时针**。
## 僵尸那边 `angle()` 递减同样是视觉逆时针，所以负值直接对应 -1，两者天然对齐。
## `spin_period = 0`（不转）时给逆时针，随便挑一个方向，至少和"逆时针漩涡"这个默认表述一致。
func _pull_swirl_dir() -> float:
	if is_zero_approx(spin_period):
		return -1.0
	return -1.0 if spin_period < 0.0 else 1.0


## 把本漩涡登记过的减速全部摘掉
func _clear_all_slow() -> void:
	for z in _slowed:
		if is_instance_valid(z):
			z.clear_vortex_slow(self)
	_slowed.clear()


## 漩涡消失（打满 5 秒淡出 / 切场景）→ 立刻解掉所有减速
## ⚠️ 牵引不用管：已经移交给僵尸自己走了，终点是固定的几何中心，漩涡没了照样走完
func _exit_tree() -> void:
	_clear_all_slow()


## 这一只能不能被漩涡影响：活着 + 状态位匹配（空中/地下/载具等按 mask 排除）
func _can_affect(z: Zombie000Base) -> bool:
	if not is_instance_valid(z) or not is_instance_valid(z.hp_component):
		return false
	if z.hp_component.is_death:
		return false
	if tick_attack_mask != 0 and (z.curr_be_attack_status & tick_attack_mask) == 0:
		return false
	return true


## 脚底点是否落在矩形内（不算行号、不碰受击框 —— 与命中瞬间那次挂水同口径）
## ⚠️ `center` 是**判定框中心**（= 本节点位置 + `tick_area_offset`），不是本节点位置
func _in_tick_area(z: Zombie000Base, center: Vector2, half: Vector2) -> bool:
	if absf(z.global_position.x - center.x) > half.x:
		return false
	if absf(z.global_position.y - center.y) > half.y:
		return false
	return true


## 按经过时间刷新缩放 / 透明度 / 自转。返回 false 表示已经该销毁了
func _refresh(t: float) -> bool:
	var alpha: float = 1.0
	var grow: float = 1.0
	if birth_time > 0.0 and t < birth_time:
		## 入场：同时淡入 + 从 birth_scale 涨到 1.0（先快后慢，涌出来的感觉）
		var k: float = t / birth_time
		alpha = k
		grow = lerpf(birth_scale, 1.0, 1.0 - (1.0 - k) * (1.0 - k))
	elif life_time > 0.0:
		## 停留期满 → 淡出
		var fade_start: float = birth_time + life_time
		if t >= fade_start:
			var f: float = (t - fade_start) / maxf(fade_out_time, 0.001)
			if f >= 1.0:
				return false
			alpha = 1.0 - f
	if is_instance_valid(sprite):
		## 缩放和自转都在 Sprite 上：等比缩放不会因为旋转而变形
		sprite.scale = Vector2.ONE * (_base_scale * grow)
		if spin_period != 0.0:
			var spin: float = TAU * t / spin_period
			sprite.rotation = spin
			## 涟漪吃同一个角度：两层严丝合缝地同步转，叠在一起才看不出是两层
			## （涟漪的 scale 归 Tween 管，这里绝不能碰）
			if is_instance_valid(ripple):
				ripple.rotation = spin
	modulate.a = alpha
	return true
