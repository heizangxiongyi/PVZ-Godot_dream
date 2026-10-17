class_name ChlorophyllVineRing
extends RefCounted

## 叶绿素藤蔓环管理类
##
## 职责：封装藤蔓环的挂载、防重复、移除、配置。
## 调用方（如 hm_item）只需要一行：ChlorophyllVineRing.attach_to_plant(plant)
##
## 架构说明：
## - 藤蔓环挂在「植物节点」下作为子节点 → 植物消失时自动清理，无需手动管内存
## - 层级用「绝对值」：环 999、相框 1000，都设 z_as_relative = false，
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
## 999 = 高于所有植物(10~260)与僵尸(30~280)，低于子弹(4001) / 阳光(4002) / 手持(9999)
## 相框是 1000（在 09_chlorophyll_vine.tscn 里写死），永远压在环之上
const RING_Z_INDEX := 999

## 藤蔓环缩放比例（1.0 = 贴图原始大小）
const RING_SCALE := 0.8

## 出现动画：从 RING_SCALE_START 放大到 RING_SCALE，时长 RING_APPEAR_DURATION 秒
const RING_SCALE_START := 0.1
const RING_APPEAR_DURATION := 0.2
## 相框分布半径（距藤蔓环中心的像素距离）
const BADGE_RADIUS := 120.0
## 4个相框的节点名（按角度分配顺序）
const BADGE_NAMES := ["相框_9点", "相框_12点", "相框_3点", "相框_6点"]

## 相框节点名前缀（用于遍历所有相框）
const BADGE_NAME_PREFIX := "相框"
## 每个相框下的「悬停区」节点名（一个不可见的 Button，鼠标移上去会变成手型光标）
const BADGE_HIT_NODE := "Button"


## 相框统一显隐：相框的 Button 子节点必须跟着一起开关。
## 否则相框隐藏时，悬停区还在，鼠标移到空位置上光标也会变成手型。
static func _set_badges_visible(ring: Node2D, p_visible: bool) -> void:
	for child in ring.get_children():
		if child.name.begins_with(BADGE_NAME_PREFIX):
			child.visible = p_visible
			var hit := child.get_node_or_null(BADGE_HIT_NODE)
			if hit != null:
				hit.visible = p_visible

## 根据植物所在行，动态分配4个相框的角度位置
## - 第一行：全在下半圆（9点→7点→5点→3点），避免被选卡槽挡住
## - 最后一行：全在上半圆（9点→11点→1点→3点），避免超出屏幕底部
## - 中间行：十字分布（9点→12点→3点→6点）
static func _assign_badge_positions(ring: Node2D, plant: Plant000Base) -> void:
	var row: int = plant.row_col.x
	var lane_count: int = Global.main_game.zombie_manager.all_zombie_rows.size()
	var angles: Array[float]

	if row == 0:
		## 第一行：下半圆，从9点(PI)到3点(0)，经过6点(PI/2)，4个点均匀间隔60°
		## Godot y轴向下：sin>0 是下方，所以 0~PI 是下半圆
		angles = [PI, 2.0 * PI / 3.0, PI / 3.0, 0.0]
	elif row == lane_count - 1:
		## 最后一行：上半圆，从9点(PI)到3点(2PI)，经过12点(3PI/2)，4个点均匀间隔60°
		## sin<0 是上方，所以 PI~2PI 是上半圆
		angles = [PI, PI + PI / 3.0, PI + 2.0 * PI / 3.0, 2.0 * PI]
	else:
		## 中间行：十字分布
		angles = [PI, -PI / 2.0, 0.0, PI / 2.0]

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
	ring.scale = Vector2(RING_SCALE_START, RING_SCALE_START)
	ring.z_as_relative = false
	ring.z_index = RING_Z_INDEX
	ring.visible = true
	## 根据植物行号动态分配相框位置
	_assign_badge_positions(ring, plant)
	## 出现动画：0.2秒内从0.1放大到0.8，back.out缓动（末尾轻微回弹）
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2(RING_SCALE, RING_SCALE), RING_APPEAR_DURATION)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	## 动画结束后显示四个方向的相框（连带各自的悬停区）
	tween.finished.connect(func():
		_set_badges_visible(ring, true)
	)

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
