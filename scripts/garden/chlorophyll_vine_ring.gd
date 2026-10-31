class_name ChlorophyllVineRing
extends RefCounted

## 叶绿素藤蔓环管理类
##
## 职责：封装藤蔓环的挂载、防重复、移除、配置。
## 调用方（如 hm_item）只需要一行：ChlorophyllVineRing.attach_to_plant(plant)
##
## 架构说明：
## - 藤蔓环挂在「植物节点」下作为子节点 → 植物消失时自动清理，无需手动管内存
## - 层级用「绝对值」：环 4001、相框 4002，都设 z_as_relative = false，
##   不叠加行容器(row*50+10)和植物根的 z_index → 看到的数字就是最终值
## - 场景脚本 vine_ring.gd 负责亮度保护（抵消植物施肥大招时的 modulate 提亮）
## - 本类只负责「挂不挂、挂在哪、怎么配」，不负责每帧渲染逻辑

## 藤蔓环场景（preload，运行时零开销）
const RING_SCENE := preload("res://scenes/garden/09_chlorophyll_vine.tscn")

## 挂在植物下的节点名（用于防重复判断和定位）
const RING_NODE_NAME := "ChlorophyllVineRing"

## 叶绿素藤蔓环支持的植物白名单（只有这些植物被叶绿素点击时才展开环）
const SUPPORTED_PLANT_TYPES := [
	Global.PlantType.P001PeaShooterSingle,	## 豌豆射手
	Global.PlantType.P040MelonPult,		## 西瓜投手
]

## 藤蔓环相对「植物节点」的偏移
## 贴图 Sprite.centered = true，所以 (0,0) 即植物节点中心
## x 负值向左 / 正值向右，y 负值向上 / 正值向下
const RING_OFFSET := Vector2(0, -25)

## 藤蔓环层级（绝对值，配 z_as_relative = false 使用）
## 4001 = 盖住植物(10~210)、僵尸(30~230)、小推车(40~240)、子弹(45~245)、
##        以及爆炸 `Bombs`(4000)；低于阳光 `Suns`(4094)、手持 4095、云影 4096（后两者另有画布）
##        ⚠️ z_index 合法范围只有 -4096~4096，写超过 4096 会被 Godot 归 0（越界）
## 相框是 4002（在 09_chlorophyll_vine.tscn 里写死），永远压在环之上
## ⚠️ 改这里必须同步改 09_chlorophyll_vine.tscn 里根节点的 z_index，两边都要一致
const RING_Z_INDEX := 4001

## 藤蔓环缩放比例（1.0 = 贴图原始大小）
const RING_SCALE := 0.8

## 相框分布半径（距藤蔓环中心的像素距离）
const BADGE_RADIUS := 120.0

## ===== 相框自身大小 =====
## 相框里的一切（展示植物、阳光条带、前景木框）都是相框的**子节点**，
## 所以只改相框的 scale，整组会一起等比缩小 —— 不用单独去缩植物。
##
## 中间行：5 个点均分整圆 72°，相邻弦长 2×120×sin36° ≈ 141px，0.75 很宽松
const BADGE_SCALE_ROOMY := 0.75
## 第一行 / 最后一行：5 个点全挤在 180° 里，间隔 45°，弦长只有 2×120×sin22.5° ≈ 92px。
## 0.75 时相框直径 69px → 间隙只剩 23px，屏幕上看着会连成一圈；
## 缩到 0.6 后直径 55px、间隙 37px，才分得开。
const BADGE_SCALE_HALF_ARC := 0.6
## 叉号贴图 90×90、场景里 scale = 1，比相框还大一圈。
## 它位置固定在 9 点，半圆时离最近的相框只有 92px 弦长，必须跟着缩，
## 否则 90px 的圆会直接压到隔壁 45° 的相框上。
const CLOSE_BADGE_SCALE_ROOMY := 1.0
const CLOSE_BADGE_SCALE_HALF_ARC := 0.75
## 5 个相框的节点名（按角度分配顺序，index 0 永远是 9 点方向的叉号）
## ⚠️ 名字只是节点标识，**不代表位置**：真正的位置由 resolve_badge_angles() 返回的角度数组决定。
##    加了第 5 个（电）之后，中间行是 5 点均分 72°，没有一个框正好落在 12/3/6 点，
##    但节点名沿用旧名不再改 —— 改了要同步改 vine_ring.gd 的 _evolve_badge_name()，
##    而且 .tscn 里的节点也要一起改名，纯属自找麻烦。
const BADGE_NAMES := ["相框_9点", "相框_12点", "相框_3点", "相框_6点", "相框_电"]

## ===== 相框里展示的植物 =====
## 索引对应 BADGE_NAMES：0 = 叉号(9点)、1 = 火、2 = 冰、3 = 水、4 = 电
## 五个框绕叉号顺时针排（第一行是逆时针），顺序固定为 火 → 冰 → 水 → 电，
## resolve_badge_angles() 返回的角度数组就按这个顺序给，所以这里不用按行分支
const BADGE_SHOW_INDEX_JALAPENO := 1
const BADGE_SHOW_INDEX_ICE_SHROOM := 2
const BADGE_SHOW_INDEX_QIONGJIANG := 3
const BADGE_SHOW_INDEX_EM_PEACH := 4

## 展示植物场景
const BADGE_PLANT_SCENE_JALAPENO := preload("res://scenes/character/plant/plant_021_jalapeno.tscn")
const BADGE_PLANT_SCENE_ICE_SHROOM := preload("res://scenes/character/plant/plant_015_ice_shroom.tscn")
const BADGE_PLANT_SCENE_QIONGJIANG := preload("res://scenes/character/plant/plant_064_qiongjiang_yulu.tscn")
const BADGE_PLANT_SCENE_EM_PEACH := preload("res://scenes/character/plant/plant_066_em_peach.tscn")

## 植物可用的区域（相框本地坐标）——条带上方，顶部允许少量溢到边框上
##   高 61：-40 ~ 21，条带顶 22 → 植物「站在」条带上，中间留 1px
##   宽 72：-36 ~ 36，比内区 73 略窄
const BADGE_PLANT_BOX := Rect2(-36.0, -40.0, 72.0, 61.0)

## 是否按 BADGE_PLANT_BOX 自动算缩放（关掉就退回下面对每个植物写死的值）
## 开着的时候，BADGE_PLANT_SCALE_* 变成「在自动结果上再乘的微调系数」
const BADGE_PLANT_AUTOFIT := true

## 每个相框内植物的缩放微调（相框本地坐标系）
## 屏幕上真正生效的缩放 = 环 0.8 × 相框 0.75 = 0.6
##   相框贴图 92px → 屏幕直径 55.2px（环本地 69px）
## 自动适配下实测：辣椒 ≈ 0.796、寒冰菇 ≈ 0.809，两个视觉分量相当
## 琼浆玉露本体是 ArtRoot 里的 AnimatedSprite2D（120×120，centered=false），
## 走 _measure_body_rect 的 AnimatedSprite2D 分支量，自动算出来约 0.5
##    1.2 倍后视觉分量和辣椒/寒冰菇接近（水球+水花本身比实心植物「虚」，默认偏小）
## ⚠️ 脉冲黄桃的贴图是 360×680 的「细高条」（本体 + 头顶一道竖向闪电），
##    按高度填满 BOX 后宽度只剩 32px（辣椒 37、寒冰菇 67），视觉上明显发细发小。
##    这里放大 1.6 倍让它跟别的相框量感相当：桃子本体撑满框内，闪电顶到上边框。
##    ⚠️ 再大（>1.7）闪电就会探到木框外面，别继续加。
const BADGE_PLANT_SCALE_JALAPENO := 1.0
const BADGE_PLANT_SCALE_ICE_SHROOM := 1.0
const BADGE_PLANT_SCALE_QIONGJIANG := 1.2
const BADGE_PLANT_SCALE_EM_PEACH := 1.6

## 每个相框内植物的位置微调（相框本地坐标，y 正值向下），在「自动居中」之后叠加
## 默认 (0,0) = 本体中心对齐 BADGE_PLANT_BOX 中心
## 琼浆玉露：放大到 1.2 后顶部的水花贴住了上边框，整体往下沉一点更稳
##   5px 本地 ≈ 屏幕 3px（中间行框 0.75）/ 2.4px（半圆行框 0.6）
const BADGE_PLANT_OFFSET_QIONGJIANG := Vector2(0, 5)

## 相框内植物节点名（防重复用；各相框下各自一个，同名不冲突）
const BADGE_PLANT_NODE_NAME := "BadgeShowPlant"

## ===== 相框底部的阳光条带 + 前景木框（全部运行时用 Node2D 画，场景里没有）=====
## 条带是一个纯自绘脚本（scripts/garden/badge_sun_cost.gd），
## 用 draw_rect / draw_string / draw_texture_rect 直接往画布上画，
## 坐标就是像素 —— 没有 Control、没有 offset/anchor/size、没有布局方向，
## 也就不存在「编辑器里看到的位置和运行时不一样」这种事。
## 木框是 Sprite2D，z_index = 1（相框 4002 + 1 = 4003），压在条带左/右/底边上。
const BADGE_SUN_STRIP_SCRIPT := preload("res://scripts/garden/badge_sun_cost.gd")
const BADGE_SUN_STRIP_NODE_NAME := "SunCost"
## 条带整体相对相框中心的偏移（相框本地坐标，y 正值向下）
const BADGE_SUN_STRIP_OFFSET := Vector2(0, 22)
const BADGE_FRAME_NODE_NAME := "FrameFront"
const BADGE_FRAME_TEXTURE := preload("res://assets/image/ui/ui_card/SeedChooser_ImitaterAddOn_1to1_92_FrameFront.png")
const BADGE_FRAME_Z_INDEX := 1
## 阳光消耗不在这里写常量：条带上的数字直接取 EVOLVE_MAP 里的 *_cost，
## 保证「看到的价」和「实际扣的价」永远一致（以前是两处写死的常量，改一处容易漏另一处）
##   辣椒 125 / 寒冰菇 75 / 琼浆玉露 25（= 这几株被展示植物自己的阳光价）

## 是否隐藏植物自带的落地阴影（相框里不需要"站在地上"的感觉）
const BADGE_PLANT_HIDE_SHADOW := true
## 阴影节点名（Plant000Base 根下）
const BADGE_PLANT_SHADOW_NODE := "Shadow"

## 屋顶关卡特例（列索引从 0 开始）：
##   第一行前两格 = col 0、1   → 按中间行处理（十字分布）
##   最后一行第 5 格起 = col ≥ 4 → 按中间行处理（十字分布）
## 原因：屋顶第一行左侧是房子和斜坡、最后一行右侧没有屋顶边缘，
## 那几格不存在「被选卡槽挡住」或「超出屏幕底部」的问题，不该占用半圆布局
const ROOF_FIRST_ROW_NORMAL_COL_MAX := 1
const ROOF_LAST_ROW_NORMAL_COL_MIN := 4

## 当前关卡是不是屋顶关。
## 屋顶的第一行左侧是房子 + 斜坡、最后一行右侧没有屋檐，
## 所以这两个方向上有几格并不需要「让位」的半圆布局。
static func _is_roof_level() -> bool:
	var para := Global.game_para
	if para == null:
		return false
	return para.game_sences == Global.MainScenes.MainGameRoof

## 这株植物所在的行是否要用「半圆」布局（第一行 / 最后一行，含屋顶关卡特例）
## 抽出来是因为有两个地方要用同一套判断：排角度、以及决定相框要不要缩小。
## 两边各写一遍迟早会不一致（改一处忘一处），所以只留这一份。
static func is_half_arc_layout(row: int, col: int, lane_count: int, is_roof: bool) -> bool:
	var is_first_row: bool = row == 0
	var is_last_row: bool = row == lane_count - 1
	## 屋顶关卡特例：这几格按「正常行」（中间行的均分分布）处理
	if is_roof:
		if is_first_row and col <= ROOF_FIRST_ROW_NORMAL_COL_MAX:
			is_first_row = false
		elif is_last_row and col >= ROOF_LAST_ROW_NORMAL_COL_MIN:
			is_last_row = false
	return is_first_row or is_last_row

## 纯逻辑：算出各相框的角度（不碰节点、不读 Global，方便单独验证）
## 返回顺序 = BADGE_NAMES：[叉号, 火(辣椒), 冰(寒冰菇), 水(琼浆玉露), 电(脉冲黄桃)]
## ⚠️ 返回长度 = option_count + 1（含叉号）。调用方按 BADGE_NAMES 遍历时要防越界。
##
## 叉号永远是 index 0、永远在 9 点（PI）；其余选项从它出发沿圆弧**均分**：
##   中间行：整圆 360°，步长 = 360° / (选项数+1)，顺时针（Godot y 轴向下，角度增大 = 视觉顺时针）
##   最后一行：上半圆 180°，步长 = 180° / 选项数，顺时针（避开屏幕底部）
##   第一行：下半圆 180°，步长 = 180° / 选项数，逆时针（角度减小，避开顶部选卡槽）
##
## option_count = 这株植物实际有几个进化选项（不含叉号）：
##   豌豆射手 4 个（火/冰/水/电）→ 整圆 72°、半圆 45°，和以前完全一致
##   西瓜投手 2 个（火/冰）      → 整圆 120°、半圆 90°
## ⚠️ 必须按「实际选项数」而不是固定 5 个来分：西瓜只有火冰两个框，
##    若仍用 5 等分，它们会停在 108° 和 36° 两个偏上的位置，
##    下方空出一大片 —— 就是玩家看到「两个框歪在上面」的原因。
## row / col 从 0 开始；lane_count 是总行数
static func resolve_badge_angles(
	row: int, col: int, lane_count: int, is_roof: bool, option_count: int = 4
) -> Array[float]:
	## total 含叉号；最少 2（叉号 + 1 个选项），否则下面要除以 0
	var total: int = maxi(2, option_count + 1)
	## 整圆 total 等分、半圆 (total-1) 等分（半圆两端是两个端点，间隔段数少 1）
	var full_step: float = 2.0 * PI / float(total)
	var half_step: float = PI / float(total - 1)

	var is_first_row: bool = row == 0
	var is_last_row: bool = row == lane_count - 1
	if is_roof:
		if is_first_row and col <= ROOF_FIRST_ROW_NORMAL_COL_MAX:
			is_first_row = false
		elif is_last_row and col >= ROOF_LAST_ROW_NORMAL_COL_MIN:
			is_last_row = false

	var angles: Array[float] = []
	if is_first_row:
		## 第一行：下半圆，从 9 点(PI) 逆时针（角度减小）到 3 点(0)
		## Godot y 轴向下：sin>0 是下方，所以 0~PI 是下半圆
		for i in total:
			angles.append(PI - half_step * float(i))
		return angles
	if is_last_row:
		## 最后一行：上半圆，从 9 点(PI) 顺时针（角度增大）到 3 点(2PI)
		## sin<0 是上方，所以 PI~2PI 是上半圆
		for i in total:
			angles.append(PI + half_step * float(i))
		return angles
	## 中间行：整圆均分 total 份，从 9 点顺时针
	for i in total:
		angles.append(PI + full_step * float(i))
	return angles

## 根据植物所在行，动态分配相框的角度位置 + 决定相框要缩多小
## - 第一行：全在下半圆（避免被选卡槽挡住）
## - 最后一行：全在上半圆（避免超出屏幕底部）
## - 中间行：整圆均分
## - 屋顶关卡特例见 ROOF_FIRST_ROW_NORMAL_COL_MAX / ROOF_LAST_ROW_NORMAL_COL_MIN
## ⚠️ 分几份由「这株植物有几个进化选项」决定，不是固定 5 份，见 resolve_badge_angles()
static func _assign_badge_positions(ring: Node2D, plant: Plant000Base) -> void:
	var lane_count: int = Global.main_game.zombie_manager.all_zombie_rows.size()
	var is_roof: bool = _is_roof_level()
	var row: int = plant.row_col.x
	var col: int = plant.row_col.y
	## 选项数 = EVOLVE_MAP 里除 *_cost 之外的键（火/冰/水/电）
	var config := get_evolve_config(plant.plant_type)
	var option_count: int = 0
	for key: String in config.keys():
		if not key.ends_with("_cost"):
			option_count += 1
	var angles := resolve_badge_angles(row, col, lane_count, is_roof, option_count)

	## 半圆只排 180°，5 个框挤在一起 → 整组缩小；中间行很宽松 → 用原尺寸
	var half_arc: bool = is_half_arc_layout(row, col, lane_count, is_roof)
	var badge_scale: float = BADGE_SCALE_HALF_ARC if half_arc else BADGE_SCALE_ROOMY
	var close_scale: float = CLOSE_BADGE_SCALE_HALF_ARC if half_arc else CLOSE_BADGE_SCALE_ROOMY

	for i in range(BADGE_NAMES.size()):
		## 角度数组只覆盖「叉号 + 实际选项数」，多出来的是马上要被 _remove_badge 删掉的框
		## （这里先不管位置，挂了也没人看见），但要防越界读
		if i >= angles.size():
			continue
		var badge := ring.get_node_or_null(BADGE_NAMES[i]) as Node2D
		if badge == null or not is_instance_valid(badge):
			continue
		var angle: float = angles[i]
		badge.position = Vector2(cos(angle) * BADGE_RADIUS, sin(angle) * BADGE_RADIUS)
		## 叉号和相框原始大小不一样（90 贴图 scale=1 vs 92 贴图 scale=0.75），分开给
		var s: float = close_scale if i == 0 else badge_scale
		badge.scale = Vector2(s, s)
		## 热区跟着缩：Button 是相框的子节点，尺寸是局部坐标，
		## 不重新量也行（相框缩放会一并缩放它），这里只是让数字保持可读


## 量「植物本体」的包围盒（相框本地坐标，要求 plant 的 position=0、scale=1）
## 只取 Body/BodyCorrect 下的实体贴图，排除：
##   - Shadow 阴影（86×36，会把包围盒向右撑 40px，导致看起来偏左）
##   - SleepComponent 下的 Zzz 睡眠符号
##   - Anim_* 占位（1×1，位置在 (-42,-71)，同样会撑偏）
## 换别的植物也能自动适配，不用改常量
## 返回 Rect2.ZERO（size 为 0）表示没量到东西
static func _measure_body_rect(badge: Node2D, plant: Plant000Base) -> Rect2:
	var body := plant.get_node_or_null("Body/BodyCorrect")
	if body == null:
		return Rect2()
	var rect: Rect2 = Rect2()
	var first: bool = true
	for child in body.get_children():
		var sp := child as Sprite2D
		if sp == null or not sp.visible or str(sp.name).begins_with("Anim_"):
			continue
		var r: Rect2 = sp.get_rect()
		var gt: Transform2D = sp.global_transform
		for c in [
			r.position,
			r.position + Vector2(r.size.x, 0.0),
			r.size,
			r.position + Vector2(0.0, r.size.y),
		]:
			var lp: Vector2 = badge.to_local(gt * c)
			if first:
				rect = Rect2(lp, Vector2.ZERO)
				first = false
			else:
				rect = rect.expand(lp)
	## 上面只扫 Body/BodyCorrect 的直接子节点，量不到东西时（本体是 AnimatedSprite2D 的植物）
	## 退一步去找 AnimatedSprite2D，否则琼浆玉露这种会以 scale=1 塞进 55px 的相框里
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		rect = _measure_anim_sprite_rect(badge, plant)
	return rect

## AnimatedSprite2D 当前帧在自身坐标系的包围盒
## ⚠️ AnimatedSprite2D **没有** get_rect()（那是 Sprite2D 的方法），
## 只能自己按 centered / offset / flip 手算，否则运行时报
## "Nonexistent function 'get_rect' in base 'AnimatedSprite2D'"
static func _anim_sprite_local_rect(ani: AnimatedSprite2D) -> Rect2:
	var frames: SpriteFrames = ani.sprite_frames
	if frames == null:
		return Rect2()
	var anim: StringName = ani.animation
	if not frames.has_animation(anim):
		return Rect2()
	var count: int = frames.get_frame_count(anim)
	if count <= 0:
		return Rect2()
	var tex: Texture2D = frames.get_frame_texture(anim, clampi(ani.frame, 0, count - 1))
	if tex == null:
		return Rect2()
	var size: Vector2 = tex.get_size()
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	var pos: Vector2
	if ani.centered:
		pos = -size * 0.5
	else:
		## 不居中时矩形从原点往右下长；开了翻转则往左/上长
		pos = Vector2(-size.x if ani.flip_h else 0.0, -size.y if ani.flip_v else 0.0)
	return Rect2(pos + ani.offset, size)

## 量「本体是 AnimatedSprite2D」的植物（琼浆玉露：Body/BodyCorrect/ArtRoot/Anim_idle）
## AnimatedSprite2D 不是 Sprite2D 的子类，上面那段 `child as Sprite2D` 会直接跳过它。
## 植物下可能挂着不止一个 AnimatedSprite2D（闪烁描边等）：
## 优先取名字以 Anim_ 开头的（项目里本体都这么命名），都没有时才退回面积最大的那个
static func _measure_anim_sprite_rect(badge: Node2D, plant: Plant000Base) -> Rect2:
	var best_score: float = -1.0
	var best_rect: Rect2 = Rect2()
	for node in plant.find_children("*", "AnimatedSprite2D", true, false):
		var ani := node as AnimatedSprite2D
		if ani == null or not ani.visible or ani.sprite_frames == null:
			continue
		var r: Rect2 = _anim_sprite_local_rect(ani)
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		var gt: Transform2D = ani.global_transform
		var rect: Rect2 = Rect2()
		var first: bool = true
		for c in [
			r.position,
			r.position + Vector2(r.size.x, 0.0),
			r.size,
			r.position + Vector2(0.0, r.size.y),
		]:
			var lp: Vector2 = badge.to_local(gt * c)
			if first:
				rect = Rect2(lp, Vector2.ZERO)
				first = false
			else:
				rect = rect.expand(lp)
		var area: float = absf(rect.size.x * rect.size.y)
		## 本体优先：名字带 Anim_ 前缀的加一个数量级权重
		var score: float = area + (1.0e9 if str(ani.name).begins_with("Anim_") else 0.0)
		if score > best_score:
			best_score = score
			best_rect = rect
	return best_rect

## 把展示植物塞进指定的相框
## 用图鉴同款方式：实例化植物 + init_plant(IsShow)，会自己播 idle 动画，不参与游戏逻辑
## badge_index 对应 BADGE_NAMES 的下标
## plant_scale 是「自动适配之后再乘」的微调系数
## plant_offset 是居中之后的位置微调（相框本地坐标）
static func _attach_badge_plant(
	ring: Node2D,
	badge_index: int,
	plant_scene: PackedScene,
	plant_scale: float,
	plant_offset: Vector2 = Vector2.ZERO,
) -> void:
	if plant_scene == null:
		return
	if badge_index < 0 or badge_index >= BADGE_NAMES.size():
		return
	var badge := ring.get_node_or_null(BADGE_NAMES[badge_index])
	if badge == null or not is_instance_valid(badge):
		return
	if badge.has_node(BADGE_PLANT_NODE_NAME):
		return

	var plant: Plant000Base = plant_scene.instantiate()
	## ⚠️ init_plant 必须在 add_child 之前调用（_ready 里会根据 init_type 分流）
	plant.init_plant({Plant000Base.E_PInitAttr.CharacterInitType: Character000Base.E_CharacterInitType.IsShow})
	plant.name = BADGE_PLANT_NODE_NAME
	badge.add_child(plant)

	## 阴影不要（相框里没有地面，留着会显得往右偏）
	if BADGE_PLANT_HIDE_SHADOW:
		var shadow := plant.get_node_or_null(BADGE_PLANT_SHADOW_NODE)
		if shadow is CanvasItem:
			shadow.visible = false

	## ① 先归零量本体（scale=1、position=0 时量出来的就是「原始尺寸」）
	plant.position = Vector2.ZERO
	plant.scale = Vector2.ONE
	var body_rect := _measure_body_rect(badge, plant)

	## ② 算缩放：能塞进 BADGE_PLANT_BOX 就行，再乘每个植物的微调系数
	var s: float = plant_scale
	if BADGE_PLANT_AUTOFIT and body_rect.size.x > 0.0 and body_rect.size.y > 0.0:
		s = minf(
			BADGE_PLANT_BOX.size.x / body_rect.size.x,
			BADGE_PLANT_BOX.size.y / body_rect.size.y
		) * plant_scale
	plant.scale = Vector2(s, s)

	## ③ 定位：水平+垂直都居中（本体中心对齐到 BOX 中心），再叠加每种植物的微调
	##    条带会挡住植物底部一小部分（脚），属预期效果
	plant.position = Vector2(
		-body_rect.get_center().x * s,
		BADGE_PLANT_BOX.get_center().y - body_rect.get_center().y * s
	) + plant_offset

## 按配置把所有展示植物摆进相框
## 挂哪几个相框由「这株植物能进化成什么」决定：
##   豌豆射手 → 辣椒(火) + 寒冰菇(冰) + 琼浆玉露(水) + 脉冲黄桃(电)，四个都挂
##   西瓜投手 → 只有辣椒(火) + 寒冰菇(冰)，水/电两个框连框带植物一起删掉，
##             否则会留一个空圆环，玩家点了没反应
static func _attach_all_badge_plants(ring: Node2D, plant: Plant000Base) -> void:
	var config := get_evolve_config(plant.plant_type)

	_attach_badge_plant(
		ring, BADGE_SHOW_INDEX_JALAPENO,
		BADGE_PLANT_SCENE_JALAPENO, BADGE_PLANT_SCALE_JALAPENO
	)
	_attach_badge_plant(
		ring, BADGE_SHOW_INDEX_ICE_SHROOM,
		BADGE_PLANT_SCENE_ICE_SHROOM, BADGE_PLANT_SCALE_ICE_SHROOM
	)
	## 条带和木框在植物之后挂，所以同 z_index 下压在植物底部（树序决定）
	## 数字取 EVOLVE_MAP 的 *_cost —— 条带上写的价就是实际扣的价
	_attach_badge_deco(ring, BADGE_SHOW_INDEX_JALAPENO, int(config.get("fire_cost", 125)))
	_attach_badge_deco(ring, BADGE_SHOW_INDEX_ICE_SHROOM, int(config.get("ice_cost", 75)))

	## 水进化 / 电进化：只有配了目标植物和价格才挂，否则整个相框删掉
	_attach_optional_badge(
		ring, config, "water", BADGE_SHOW_INDEX_QIONGJIANG,
		BADGE_PLANT_SCENE_QIONGJIANG, BADGE_PLANT_SCALE_QIONGJIANG,
		BADGE_PLANT_OFFSET_QIONGJIANG
	)
	_attach_optional_badge(
		ring, config, "electric", BADGE_SHOW_INDEX_EM_PEACH,
		BADGE_PLANT_SCENE_EM_PEACH, BADGE_PLANT_SCALE_EM_PEACH
	)

	## 植物是运行时动态创建的，_ready 时还不存在，
	## 必须等全部 add_child 完成、植物 body 初始化好后，重新收集遮罩 Sprite
	ring.call_deferred("refresh_mask_sprites")


## 挂一个「可选的」进化相框：config 里有 key 和 <key>_cost 才挂，否则删掉这个框
static func _attach_optional_badge(
	ring: Node2D,
	config: Dictionary,
	key: String,
	badge_index: int,
	plant_scene: PackedScene,
	plant_scale: float,
	plant_offset: Vector2 = Vector2.ZERO,
) -> void:
	var cost_key: String = key + "_cost"
	if not config.has(key) or not config.has(cost_key):
		_remove_badge(ring, badge_index)
		return
	_attach_badge_plant(ring, badge_index, plant_scene, plant_scale, plant_offset)
	_attach_badge_deco(ring, badge_index, int(config[cost_key]))


## 删掉一个用不上的相框（连同它下面的 Button 热区、条带、木框）
## 直接 remove_child + queue_free：环是刚实例化的、没有外部引用，删掉最干净，
## 也不用再给 set_badges_visible 之类的遍历加「跳过名单」
static func _remove_badge(ring: Node2D, badge_index: int) -> void:
	if ring == null or not is_instance_valid(ring):
		return
	if badge_index < 0 or badge_index >= BADGE_NAMES.size():
		return
	var badge := ring.get_node_or_null(BADGE_NAMES[badge_index])
	if badge == null or not is_instance_valid(badge):
		return
	ring.remove_child(badge)
	badge.queue_free()


## 取藤蔓环「环体 Sprite」上那个卡槽遮罩材质实例
## 环体、4 个相框、条带、木框共用同一个实例，所以 uniform 只要在环体上写一次，
## 其余全跟着变；新加的节点不用再单独注册到 _mask_sprites 里
static func _shared_mask_material(ring: Node2D) -> ShaderMaterial:
	var sp := ring.get_node_or_null("Sprite") as Sprite2D
	if sp != null and sp.material is ShaderMaterial:
		return sp.material as ShaderMaterial
	return null


## 给指定相框挂「阳光条带 + 前景木框」
## 全部在运行时创建，场景文件里没有这两个节点
## sun_cost 就是写在条带上的数字
static func _attach_badge_deco(ring: Node2D, badge_index: int, sun_cost: int) -> void:
	if badge_index < 0 or badge_index >= BADGE_NAMES.size():
		return
	var badge := ring.get_node_or_null(BADGE_NAMES[badge_index]) as Node2D
	if badge == null or not is_instance_valid(badge):
		return
	var mask_mat := _shared_mask_material(ring)

	## ① 阳光条带（自绘 Node2D）
	if not badge.has_node(BADGE_SUN_STRIP_NODE_NAME):
		var strip: Node2D = BADGE_SUN_STRIP_SCRIPT.new()
		strip.name = BADGE_SUN_STRIP_NODE_NAME
		strip.position = BADGE_SUN_STRIP_OFFSET
		if mask_mat != null:
			strip.material = mask_mat
		badge.add_child(strip)
		strip.call("setup", str(sun_cost))

	## ② 前景木框（Sprite2D），压住条带的左/右/底边，做出「条带塞进框里」的效果
	if not badge.has_node(BADGE_FRAME_NODE_NAME):
		var frame := Sprite2D.new()
		frame.name = BADGE_FRAME_NODE_NAME
		frame.texture = BADGE_FRAME_TEXTURE
		frame.z_index = BADGE_FRAME_Z_INDEX
		if mask_mat != null:
			frame.material = mask_mat
		badge.add_child(frame)

## 给植物挂藤蔓环（已挂过则静默跳过，不会越叠越多）
static func attach_to_plant(plant: Plant000Base) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	## 白名单：只有豌豆射手和西瓜投手才展开藤蔓环，其他植物点了没用
	if not SUPPORTED_PLANT_TYPES.has(plant.plant_type):
		return
	if plant.has_node(RING_NODE_NAME):
		return
	var ring: Node2D = RING_SCENE.instantiate()
	ring.name = RING_NODE_NAME
	plant.add_child(ring)
	## 软暂停（左下角暂停按钮）期间也要能点相框做叶绿素进化：
	## 环挂在植物下、植物是 PAUSABLE，不显式设 ALWAYS 的话暂停时 _input 不跑（也收不到展开 tween）。
	ring.process_mode = Node.PROCESS_MODE_ALWAYS
	ring.position = RING_OFFSET
	ring.z_as_relative = false
	ring.z_index = RING_Z_INDEX
	ring.visible = true
	## 根据植物行号动态分配相框位置
	_assign_badge_positions(ring, plant)
	## 往相框里放展示植物（12点火爆辣椒 / 3点寒冰菇 / 6点琼浆玉露）
	## 挂哪几个由这株植物能进化成什么决定，没有水进化的会删掉 6 点框
	_attach_all_badge_plants(ring, plant)
	## 展开动画交给环自己播（0.1 → 0.8，0.2 秒，back.out），播完显示相框。
	## tween 句柄由环持有，这样展开途中被点收起时能 kill 掉，
	## 不会出现两个 tween 抢 scale、以及 finished 回调在节点释放后还去访问 self
	ring.play_appear(Vector2(RING_SCALE, RING_SCALE))

## 从植物上移除藤蔓环（没有则静默跳过）
static func detach_from_plant(plant: Plant000Base) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	if plant.has_node(RING_NODE_NAME):
		plant.get_node(RING_NODE_NAME).queue_free()

## 判断植物上是否已有藤蔓环
static func has_ring(plant: Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	return plant.has_node(RING_NODE_NAME)

# ============================ 五、叶绿素进化 ============================
##
## 点击相框里的辣椒/寒冰菇/琼浆玉露/脉冲黄桃，消耗阳光把植物进化成对应版本。
## 进化路线：
##   豌豆射手 P001 → 火焰豌豆 P059（125）/ 寒冰射手 P006（75）/ 水豌豆 P062（25）
##                  / 电能豌豆 P060（50）
##   西瓜投手 P040 → 火焰西瓜 P061（125）/ 冰西瓜 P045（75）
## 阳光不足时：相框里的植物变灰（模仿者材质）、条带字体变红、点击播放 buzzer 音效。
## 进化后：血量重置为满血、藤蔓环自动收起。

## 进化类型
enum E_EvolveType {
	Fire,     ## 火焰进化（辣椒）
	Ice,      ## 寒冰进化（寒冰菇）
	Water,    ## 水进化（琼浆玉露）
	Electric, ## 电进化（脉冲黄桃）
}

## 每种支持进化的植物对应的进化目标和阳光消耗
## key: 原植物类型
## value: { "fire"/"ice"/"water"/"electric": 目标植物, "*_cost": 阳光 }
## 没有某个分支的植物，那个相框整个不挂（西瓜投手没有水/电）
## 价格沿用「被展示植物自己的阳光价」：辣椒 125 / 寒冰菇 75 / 琼浆玉露 25 / 脉冲黄桃 50
const EVOLVE_MAP := {
	Global.PlantType.P001PeaShooterSingle: {
		"fire": Global.PlantType.P059FirePea,
		"ice": Global.PlantType.P006SnowPea,
		"water": Global.PlantType.P062WaterPea,
		"electric": Global.PlantType.P060ElectricPea,
		"fire_cost": 125,
		"ice_cost": 75,
		"water_cost": 25,
		"electric_cost": 50,
	},
	Global.PlantType.P040MelonPult: {
		"fire": Global.PlantType.P061FireMelonPult,
		"ice": Global.PlantType.P045WinterMelon,
		"fire_cost": 125,
		"ice_cost": 75,
	},
}

## 阳光不足时条带字体的颜色（红色）
const INSUFFICIENT_TEXT_COLOR := Color(1.0, 0.2, 0.2, 1.0)
## 正常时条带字体的颜色（深棕，和 badge_sun_cost.gd 默认值一致）
const NORMAL_TEXT_COLOR := Color(33.0 / 255.0, 18.0 / 255.0, 9.0 / 255.0, 1.0)

## 获取植物的进化配置（不支持进化的植物返回空字典）
static func get_evolve_config(plant_type: Global.PlantType) -> Dictionary:
	if EVOLVE_MAP.has(plant_type):
		return EVOLVE_MAP[plant_type]
	return {}

## 获取当前阳光值
static func get_current_sun() -> int:
	if Global.main_game == null or Global.main_game.card_manager == null:
		return 0
	return Global.main_game.card_manager.card_slot_battle.sun_value

## 扣除阳光
static func spend_sun(amount: int) -> void:
	if Global.main_game == null or Global.main_game.card_manager == null:
		return
	Global.main_game.card_manager.card_slot_battle.sun_value -= amount

## 执行植物进化
## plant: 原植物节点
## evolve_type: 进化类型（Fire / Ice / Water / Electric）
## 返回: 是否进化成功（阳光不足时返回 false，并播放 buzzer 音效）
static func evolve_plant(plant: Plant000Base, evolve_type: E_EvolveType) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false

	var config := get_evolve_config(plant.plant_type)
	if config.is_empty():
		return false

	var cost_key := "fire_cost"
	var target_key := "fire"
	match evolve_type:
		E_EvolveType.Fire:
			cost_key = "fire_cost"
			target_key = "fire"
		E_EvolveType.Ice:
			cost_key = "ice_cost"
			target_key = "ice"
		E_EvolveType.Water:
			cost_key = "water_cost"
			target_key = "water"
		E_EvolveType.Electric:
			cost_key = "electric_cost"
			target_key = "electric"
	## 这株植物没有对应的进化分支（比如西瓜投手点水相框）——直接当失败
	if not config.has(cost_key) or not config.has(target_key):
		return false
	var cost: int = config[cost_key]
	var target_type: Global.PlantType = config[target_key]

	## 检查阳光是否足够
	if get_current_sun() < cost:
		SoundManager.play_other_SFX("buzzer")
		return false

	## 扣除阳光
	spend_sun(cost)

	## 获取植物格子
	var plant_cell = plant.plant_cell
	if plant_cell == null:
		return false

	## 收起所有藤蔓环（在删除植物之前）
	var tree := plant.get_tree()
	if tree != null:
		tree.call_group("chlorophyll_vine_rings", "collapse")

	## 替换植物：先删旧的，再建新的
	## 主游戏用 PlantCell（不是花园的 PlantCellGarden）：
	##   - 删除：one_plant_free() 清理状态 + queue_free() 删节点
	##   - 创建：create_plant(type)
	## ⚠️ 关键：必须先清空 plant_in_cell 里的引用，否则非紫卡植物的
	##    create_plant 会检测到"当前位置已有植物"直接 return（紫卡不检查所以冰西瓜能成功）
	var old_condition: Resource = Global.get_plant_info(plant.plant_type, Global.PlantInfoAttribute.PlantConditionResource)
	var old_place = old_condition.place_plant_in_cell
	plant_cell.one_plant_free(plant)
	plant_cell.plant_in_cell[old_place] = null
	plant.queue_free()
	plant_cell.call_deferred("create_plant", target_type)

	return true
