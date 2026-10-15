class_name ChlorophyllVineRing
extends RefCounted

## 叶绿素藤蔓环管理类
##
## 职责：封装藤蔓环的挂载、防重复、移除、配置。
## 调用方（如 hm_item）只需要一行：ChlorophyllVineRing.attach_to_plant(plant)
##
## 架构说明：
## - 藤蔓环挂在「植物节点」下作为子节点 → 植物消失时自动清理，无需手动管内存
## - z_index = -1 → 压在植物下一层，不遮住植物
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

## 相对植物根节点的层级：-1 = 先于植物绘制，被植物盖住
const RING_Z_INDEX := -1

## 藤蔓环缩放比例（1.0 = 贴图原始大小）
const RING_SCALE := 0.8

## 出现动画：从 RING_SCALE_START 放大到 RING_SCALE，时长 RING_APPEAR_DURATION 秒
const RING_SCALE_START := 0.1
const RING_APPEAR_DURATION := 0.2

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
	ring.z_index = RING_Z_INDEX
	ring.visible = true
	## 出现动画：0.2秒内从0.1放大到0.8，back.out缓动（末尾轻微回弹）
	var tween := ring.create_tween()
	tween.tween_property(ring, "scale", Vector2(RING_SCALE, RING_SCALE), RING_APPEAR_DURATION)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_BACK)
	## 动画结束后显示左上角的模仿者图标
	tween.finished.connect(func():
		var badge = ring.get_node_or_null("ImitaterBadge")
		if badge != null and is_instance_valid(badge):
			badge.visible = true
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
