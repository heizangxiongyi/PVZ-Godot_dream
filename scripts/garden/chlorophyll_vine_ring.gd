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
## 4个相框的节点名（按角度分配顺序，index 0 永远是 9 点方向的叉号）
const BADGE_NAMES := ["相框_9点", "相框_12点", "相框_3点", "相框_6点"]

## ===== 相框里展示的植物 =====
## 索引对应 BADGE_NAMES：0 = 9点(叉号)、1 = 12点、2 = 3点、3 = 6点
## 火爆辣椒固定放 index 1（12 点方向）：
##   1) 中间行·十字形：正上方就是 -PI/2，index 1
##   2) 最后一行·上半圆弧 [PI, 4PI/3, 5PI/3, 2PI]：以 9 点(PI) 为起点顺时针(角度增大)最近 → index 1
##   3) 第一行·下半圆弧 [PI, 2PI/3, PI/3, 0]：以 9 点(PI) 为起点逆时针(角度减小)最近 → index 1
## 所以不用按行分支，固定用 index 1 即可；BADGE_NAMES 的分配顺序保证了这个位置
## 寒冰菇固定放 index 2（3 点方向）
const BADGE_SHOW_INDEX_JALAPENO := 1
const BADGE_SHOW_INDEX_ICE_SHROOM := 2

## 展示植物场景
const BADGE_PLANT_SCENE_JALAPENO := preload("res://scenes/character/plant/plant_021_jalapeno.tscn")
const BADGE_PLANT_SCENE_ICE_SHROOM := preload("res://scenes/character/plant/plant_015_ice_shroom.tscn")

## 阳光消耗（写在条带上的数字）
## ⚠️ 和 scripts/autoload/global.gd 的 PlantInfo[PlantType.P0xx][SunCost] 保持一致，
##    那边改了这里要跟着改（不直接查 Global 是因为本类是 RefCounted 的静态方法，
##    没必要为了一个固定数字去依赖运行时单例）
const BADGE_PLANT_COST_JALAPENO := 125
const BADGE_PLANT_COST_ICE_SHROOM := 75

## ===== 相框底部的阳光条带 =====
## 相框贴图 92px、中心为原点。逐像素扫描内区（深色区）边界：
##   水平中线 y=46：边框 x 1~8 / 83~90，内区 x 9~82 → 本地 x ∈ [-37, 37]
##   垂直中线 x=46：边框 y 1~9 / 83~90，内区 y 10~82 → 本地 y ∈ [-36, 37]
##   内区四角带圆角（半径约 5px），不是方角
##
## ⚠️ 条带**故意做得比内区大**：左右各伸出 3px、底部伸出 5px，
##    伸出去的部分全压在木框底下，由前景木框（FrameFront）盖住边缘。
##    这就是种子卡的做法 —— 不靠「算准内区边界」，而是让框当前景去遮，
##    这样任何缩放、取整、抗锯齿都不会在边缘露出深棕细缝。
const COST_STRIP_RECT := Rect2(-40.0, 22.0, 80.0, 20.0)
## 条带底部被木框盖住的高度。数字要在这个高度以上垂直居中，
## 直接铺满整条会在视觉上往下沉 2~3px
const COST_STRIP_BOTTOM_OVERFLOW := 5.0
## 条带底色：RGB(185, 165, 134)，取自参考图像素统计（平均色；最高频是 184,165,132）
## 比原先的 231,221,200 更暗更接近卡其，和木框的暖棕色调更贴
## ⚠️ alpha 必须 1.0：0.96 会透出底下的深棕内区，整体压暗约 5 个色阶，
##    屏幕上就不是取到的那个 RGB 了
const COST_STRIP_COLOR := Color(0.7255, 0.6471, 0.5255, 1.0)
const COST_STRIP_BORDER_COLOR := Color(0.353, 0.180, 0.078, 1.0)
## 只在顶边画 1px 描边（和植物区的分界线）
## 左右和底部一律不描边 —— 那里已经被木框盖住了，画了也看不见
const COST_STRIP_BORDER_WIDTH := 1
## 条带自身不需要圆角：左右和底部在框底下，顶部要平直地和植物区分界
const COST_STRIP_CORNER_RADIUS := 0
## 数字用深棕（浅底上比纯黑柔一点，和木框更搭）
const COST_TEXT_COLOR := Color(0.129, 0.071, 0.035, 1.0)
const COST_FONT_SIZE := 12
const COST_FONT := preload("res://assets/fonts/SIMSUN.TTC")
## 条带节点名（防重复用）；z_index 与植物相同，靠「后 add」压在植物之上
const COST_STRIP_NODE_NAME := "SunCostStrip"
const COST_STRIP_Z_INDEX := 0

## ===== 前景木框（把条带溢出的边缘压住）=====
## 相框贴图内区挖空后的「只有框」版本（assets 里另存的新文件，原图没动）
## 盖在条带上面 → 条带伸进框底的部分被框体遮住，看起来就是「条带塞在框里」
const COST_STRIP_FRAME_TEXTURE := preload(
	"res://assets/image/ui/ui_card/SeedChooser_ImitaterAddOn_1to1_92_FrameFront.png"
)
const COST_STRIP_FRAME_NODE_NAME := "FrameFront"
## 比条带高一级（4002 → 4003），保证压住条带；再高就会碰到道具动画的 4004
const COST_STRIP_FRAME_Z_INDEX := 1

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
const BADGE_PLANT_SCALE_JALAPENO := 1.0
const BADGE_PLANT_SCALE_ICE_SHROOM := 1.0

## 相框内植物节点名（防重复用；各相框下各自一个，同名不冲突）
const BADGE_PLANT_NODE_NAME := "BadgeShowPlant"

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

## 纯逻辑：算出 4 个相框的角度（不碰节点、不读 Global，方便单独验证）
## row / col 从 0 开始；lane_count 是总行数
static func resolve_badge_angles(row: int, col: int, lane_count: int, is_roof: bool) -> Array[float]:
	var is_first_row: bool = row == 0
	var is_last_row: bool = row == lane_count - 1

	## 屋顶关卡特例：这几格按「正常行」（中间行的十字分布）处理
	if is_roof:
		if is_first_row and col <= ROOF_FIRST_ROW_NORMAL_COL_MAX:
			is_first_row = false
		elif is_last_row and col >= ROOF_LAST_ROW_NORMAL_COL_MIN:
			is_last_row = false

	if is_first_row:
		## 第一行：下半圆，从9点(PI)到3点(0)，经过6点(PI/2)，4个点均匀间隔60°
		## Godot y轴向下：sin>0 是下方，所以 0~PI 是下半圆
		return [PI, 2.0 * PI / 3.0, PI / 3.0, 0.0]
	if is_last_row:
		## 最后一行：上半圆，从9点(PI)到3点(2PI)，经过12点(3PI/2)，4个点均匀间隔60°
		## sin<0 是上方，所以 PI~2PI 是上半圆
		return [PI, PI + PI / 3.0, PI + 2.0 * PI / 3.0, 2.0 * PI]
	## 中间行：十字分布
	return [PI, -PI / 2.0, 0.0, PI / 2.0]

## 根据植物所在行，动态分配4个相框的角度位置
## - 第一行：全在下半圆（9点→7点→5点→3点），避免被选卡槽挡住
## - 最后一行：全在上半圆（9点→11点→1点→3点），避免超出屏幕底部
## - 中间行：十字分布（9点→12点→3点→6点）
## - 屋顶关卡特例见 ROOF_FIRST_ROW_NORMAL_COL_MAX / ROOF_LAST_ROW_NORMAL_COL_MIN
static func _assign_badge_positions(ring: Node2D, plant: Plant000Base) -> void:
	var lane_count: int = Global.main_game.zombie_manager.all_zombie_rows.size()
	var angles := resolve_badge_angles(plant.row_col.x, plant.row_col.y, lane_count, _is_roof_level())

	for i in range(BADGE_NAMES.size()):
		var badge := ring.get_node_or_null(BADGE_NAMES[i])
		if badge != null and is_instance_valid(badge):
			var angle: float = angles[i]
			badge.position = Vector2(cos(angle) * BADGE_RADIUS, sin(angle) * BADGE_RADIUS)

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
	return rect

## 往相框底部加一条阳光条带（浅色底 + 深棕描边 + 居中数字）
## 层级压在植物之上：万一植物底部略微压到条带，看起来就是「植物被条带截住」，
## 和种子卡是同一种观感
static func _attach_cost_strip(badge: Node2D, sun_cost: int) -> void:
	if badge.has_node(COST_STRIP_NODE_NAME):
		return

	var panel := Panel.new()
	panel.name = COST_STRIP_NODE_NAME
	panel.position = COST_STRIP_RECT.position
	panel.size = COST_STRIP_RECT.size
	## 只是装饰，绝不能抢鼠标（相框的命中判定是 vine_ring.gd 自己算的几何判定）
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = COST_STRIP_Z_INDEX
	## 复用相框身上那个 ShaderMaterial（环 + 4 相框 + 条带共用同一个实例）
	## 好处：
	##   1. 卡槽遮罩自动生效 —— 遮罩只 discard 屏幕 UV 落在卡槽矩形内的像素，
	##      不看 TEXTURE，所以对 Panel/Label 一样管用；又是同一个材质实例，
	##      已有的 uniform 值直接继承，不用再往 vine_ring.gd 里加收集逻辑
	##   2. 否则会出现「选卡期间相框被裁没了、条带还浮在卡槽上」的鬼影
	var shared_mat := (badge as CanvasItem).material
	if shared_mat is ShaderMaterial:
		panel.material = shared_mat

	var sb := StyleBoxFlat.new()
	sb.bg_color = COST_STRIP_COLOR
	sb.border_color = COST_STRIP_BORDER_COLOR
	## 只描顶边：左右和底部留描边，会在米色和内区之间形成一条深色细线，
	## 视觉上就是「条带周围还有一圈缝」
	sb.border_width_top = COST_STRIP_BORDER_WIDTH
	sb.set_corner_radius_all(COST_STRIP_CORNER_RADIUS)
	sb.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", sb)

	var label := Label.new()
	label.name = "CostLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## 和条带共用同一个材质实例，卡槽遮罩一起生效
	if shared_mat is ShaderMaterial:
		label.material = shared_mat
	var ls := LabelSettings.new()
	ls.font = COST_FONT
	ls.font_size = COST_FONT_SIZE
	ls.font_color = COST_TEXT_COLOR
	label.label_settings = ls
	label.text = str(sun_cost)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(label)
	## 铺满条带的「可见部分」（必须在加进 panel 之后设，否则算出来是 0 尺寸）
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	## ⚠️ 底部那截溢出到木框底下的不算，否则数字整体往下沉 2~3px
	label.offset_bottom = -COST_STRIP_BOTTOM_OVERFLOW

	badge.add_child(panel)
	## 最后压一层前景木框，把条带溢出的左右/底部边缘全遮住
	_attach_frame_front(badge)

## 前景木框层：不透明的框体盖在条带上方，挡住条带伸进框底的那部分
## 等于把「条带边缘」交给木框去收口，不依赖像素对齐
static func _attach_frame_front(badge: Node2D) -> void:
	if not is_instance_valid(badge):
		return
	if badge.has_node(COST_STRIP_FRAME_NODE_NAME):
		return
	var frame := Sprite2D.new()
	frame.name = COST_STRIP_FRAME_NODE_NAME
	frame.texture = COST_STRIP_FRAME_TEXTURE
	frame.centered = true
	frame.position = Vector2.ZERO
	frame.z_index = COST_STRIP_FRAME_Z_INDEX
	## 和相框共用同一个 ShaderMaterial，选卡期的卡槽遮罩才能连同它一起裁掉
	var shared_mat := (badge as CanvasItem).material
	if shared_mat is ShaderMaterial:
		frame.material = shared_mat
	badge.add_child(frame)

## 把展示植物塞进指定的相框
## 用图鉴同款方式：实例化植物 + init_plant(IsShow)，会自己播 idle 动画，不参与游戏逻辑
## badge_index 对应 BADGE_NAMES 的下标
## sun_cost 写到相框底部的条带上；plant_scale 是「自动适配之后再乘」的微调系数
static func _attach_badge_plant(
	ring: Node2D,
	badge_index: int,
	plant_scene: PackedScene,
	sun_cost: int,
	plant_scale: float,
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

	## ③ 定位：水平按本体中心居中，垂直让本体底边正好落在条带上沿
	##    （-body_rect.get_center().x * s 把中心挪到相框中线；
	##      BADGE_PLANT_BOX.end.y - body_rect.end.y * s 把底边贴到 BOX 下沿）
	plant.position = Vector2(
		-body_rect.get_center().x * s,
		BADGE_PLANT_BOX.end.y - body_rect.end.y * s
	)

	## ④ 最后挂条带：它是后加的，加上 z_index=1，一定压在植物之上
	_attach_cost_strip(badge, sun_cost)

## 按配置把所有展示植物摆进相框
static func _attach_all_badge_plants(ring: Node2D) -> void:
	_attach_badge_plant(
		ring, BADGE_SHOW_INDEX_JALAPENO,
		BADGE_PLANT_SCENE_JALAPENO, BADGE_PLANT_COST_JALAPENO, BADGE_PLANT_SCALE_JALAPENO
	)
	_attach_badge_plant(
		ring, BADGE_SHOW_INDEX_ICE_SHROOM,
		BADGE_PLANT_SCENE_ICE_SHROOM, BADGE_PLANT_COST_ICE_SHROOM, BADGE_PLANT_SCALE_ICE_SHROOM
	)

## 给植物挂藤蔓环（已挂过则静默跳过，不会越叠越多）
static func attach_to_plant(plant: Plant000Base) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	if plant.has_node(RING_NODE_NAME):
		return
	var ring: Node2D = RING_SCENE.instantiate()
	ring.name = RING_NODE_NAME
	plant.add_child(ring)
	ring.position = RING_OFFSET
	ring.z_as_relative = false
	ring.z_index = RING_Z_INDEX
	ring.visible = true
	## 根据植物行号动态分配相框位置
	_assign_badge_positions(ring, plant)
	## 往相框里放展示植物（12点火爆辣椒 / 3点寒冰菇）
	_attach_all_badge_plants(ring)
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
