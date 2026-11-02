extends Plant000Base
class_name Plant006SnowPea

@onready var attack_component: AttackComponentBulletBase = $AttackComponent

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(attack_component.owner_update_speed)

## 施肥大招：禁用普攻+手动发射冰豌豆+生成冰道，子弹0.075秒一颗，动画0.15秒一次，持续10秒
func has_ultimate() -> bool:
	return true

func _on_fertilizer_ultimate() -> void:
	var attack_comp = attack_component
	var anim_tree = attack_comp.animation_tree
	## 从根源禁用普攻
	attack_comp.disable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	## 大招期间禁用眨眼，避免动画频繁打断导致贴图错位
	blink_component.change_is_enabling(false, ComponentNormBase.E_IsEnableFactor.Attack)

	## 创建反向冰道（从豌豆脚下向右延伸，纯视觉，不接入游戏逻辑）
	var ice_road_node := Node2D.new()
	var tex_rect := TextureRect.new()
	tex_rect.texture = preload("res://assets/image/main_game_item/ice.png")
	tex_rect.expand_mode = 1
	tex_rect.stretch_mode = 1
	tex_rect.offset_top = -37.0
	tex_rect.offset_left = 170.0
	tex_rect.offset_right = 170.0
	tex_rect.offset_bottom = 35.0
	tex_rect.mouse_filter = 2
	ice_road_node.add_child(tex_rect)
	ice_road_node.position = global_position
	Global.main_game.background_manager.background.add_child(ice_road_node)
	## 冰道延伸动画：0.5秒内延伸到屏幕右边缘
	var extend_tween := create_tween()
	extend_tween.tween_property(tex_rect, "size:x", 1000.0, 1.0)
	## 启动冰道减速检测协程（并行运行，不阻塞大招主循环）
	var ice_start_x: float = global_position.x
	_ice_road_slow_detect(ice_road_node, tex_rect, lane, ice_start_x)

	var bullet_interval: float = 0.075
	var anim_interval: float = 0.15
	var total_time: float = 3.0
	var shots: int = int(total_time / bullet_interval)
	var anim_timer: float = 0.0
	for i in range(shots):
		if not is_instance_valid(self) or not is_instance_valid(attack_comp):
			## 植物被销毁时清理冰道
			if is_instance_valid(ice_road_node):
				ice_road_node.queue_free()
			return
		## 🔴 大招演到一半被手套从格子里取出：此时整棵植物已经被 remove_child，
		## **不在场景树里 → get_tree() 返回 null**，下一句 await get_tree().create_timer() 直接崩：
		## "Invalid access to property or key 'process_frame' on a base object of type 'null instance'"。
		## 手套拿起植物时只把 duplicate 的视觉挂到手上，本体是真的悬空的，所以必须在这里中止。
		if not is_inside_tree():
			_abort_ultimate_on_take_out(ice_road_node)
			return
		## 直接发射冰豌豆（想多快就多快，和动画无关）
		attack_comp._shoot_bullet()
		## 动画象征性抽搐（0.15秒一次，和子弹速度无关）
		anim_timer += bullet_interval
		if anim_timer >= anim_interval:
			if anim_tree != null:
				anim_tree.set(attack_comp.attack_para, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			anim_timer = 0.0
		await get_tree().create_timer(bullet_interval).timeout
	## 恢复普攻和眨眼
	if is_instance_valid(attack_comp):
		attack_comp.enable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	blink_component.change_is_enabling(true, ComponentNormBase.E_IsEnableFactor.Attack)

	## 冰道渐变消失：1秒透明度归零后销毁
	if is_instance_valid(ice_road_node) and is_instance_valid(tex_rect):
		var fade_tween := create_tween()
		fade_tween.tween_property(tex_rect, "modulate:a", 0.0, 1.0)
		fade_tween.tween_callback(ice_road_node.queue_free)

	_end_ultimate()

## 大招演到一半、植物离开场景树（手套搬运 / 被挪走）时的收尾。
## 三件事必须做，否则放回格子后这株就废了：
##   1. 恢复普攻与眨眼 —— 本来在下面 await 之后的正常收尾里做，return 会跳过
##   2. 清掉冰道 —— 它挂在 background 下，不会跟着植物离树，留着会一直留在原地减速
##   3. 走一遍 _end_ultimate —— 否则 _is_in_ultimate 一直是 true，下次施肥直接 return（没反应）
func _abort_ultimate_on_take_out(ice_road_node: Node2D) -> void:
	if is_instance_valid(ice_road_node):
		ice_road_node.queue_free()
	if is_instance_valid(attack_component):
		attack_component.enable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	if is_instance_valid(blink_component):
		blink_component.change_is_enabling(true, ComponentNormBase.E_IsEnableFactor.Attack)
	_end_ultimate()

## 冰道减速检测协程：每帧检测，铺到哪里减速到哪里，每个僵尸只减速一次
func _ice_road_slow_detect(ice_road_node: Node2D, tex_rect: TextureRect, ice_lane: int, start_x: float) -> void:
	var slowed_zombies: Array = []
	while is_instance_valid(ice_road_node) and is_instance_valid(tex_rect):
		## 🔴 同 _on_fertilizer_ultimate：植物被手套取出后不在树里，get_tree() 是 null，
		## 走到下面的 await get_tree().process_frame 就会崩。这也是实机「一拿起寒冰射手就卡退」的同一条线。
		if not is_inside_tree():
			if is_instance_valid(ice_road_node):
				ice_road_node.queue_free()
			return
		## 冰道当前铺到的位置（动态范围，铺到哪里减速到哪里），右边缘往左偏移170像素匹配视觉
		var ice_end_x: float = start_x + tex_rect.size.x
		## 遍历当前行所有僵尸
		for zombie in Global.main_game.zombie_manager.all_zombies_2d[ice_lane]:
			if not is_instance_valid(zombie):
				continue
			## 跳过已经被这个冰道减速过的僵尸
			if slowed_zombies.has(zombie):
				continue
			## 跳过空中僵尸（气球僵尸）
			if zombie is Zombie017Balloon:
				continue
			## 判断僵尸是否在当前冰道范围内
			var zombie_x: float = zombie.global_position.x
			if zombie_x >= start_x and zombie_x <= ice_end_x:
				zombie.be_ice_decelerate(3.0, false)
				slowed_zombies.append(zombie)
		await get_tree().process_frame
