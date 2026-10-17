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
## 4个相框的节点名（按角度分配顺序）
const BADGE_NAMES := ["相框_9点", "相框_12点", "相框_3点", "相框_6点"]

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
