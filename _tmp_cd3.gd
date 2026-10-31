extends Node2D

var ps: Node2D
var comp: AttackComponentBase
var t: Timer
var zombie: Area2D

func ms(v: float) -> float:
	return round(v * 1000.0) / 1000.0

func _ready() -> void:
	ps = load("res://scenes/character/plant/plant_001_pea_shooter_single.tscn").instantiate()
	add_child(ps)
	await get_tree().process_frame
	comp = ps.get_node("AttackComponent") as AttackComponentBase
	t = comp.get_cd_timer()
	print("组件=", comp.get_script().resource_path.get_file(), " 计时器=", t.name)

	# 造一个僵尸 Area2D 与检测区重叠（collision_layer=4 = 植物敌人的僵尸层）
	zombie = Area2D.new()
	zombie.collision_layer = 4
	zombie.collision_mask = 0
	var cs = CollisionShape2D.new()
	var sh = RectangleShape2D.new(); sh.size = Vector2(60, 60)
	cs.shape = sh
	zombie.add_child(cs)
	add_child(zombie)
	zombie.global_position = ps.global_position + Vector2(300, -25)  # 检测区内
	# 等重叠建立
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("初始 is_attack_res=", comp.is_attack_res, " 重叠=", comp.detect_component.get_overlapping_areas().size() if comp.detect_component.get_node("Area2D") else -1)

	# 模拟：冷却走到只剩 0.3s
	t.start(0.3)
	await get_tree().create_timer(0.05).timeout
	print("拿起前剩余=", ms(t.time_left))
	comp.take_cd_snapshot()
	print("快照=", ms(comp.carry_cd_left))

	# 模拟搬移 remove + add
	var parent = ps.get_parent()
	parent.remove_child(ps)
	await get_tree().physics_frame
	parent.add_child(ps)
	# 调用 restore（模拟 hm_item 放下时调用）
	comp.restore_cd_snapshot()
	# 等 restore 内部 await 3 帧 + 判定完成
	for i in 8:
		await get_tree().physics_frame
	print("放下后 is_attack_res=", comp.is_attack_res, " 计时器在跑=", not t.is_stopped(), " 剩余=", ms(t.time_left), " 快照=", ms(comp.carry_cd_left))

	# 等计时器走完，看是否触发攻击（timeout）
	# 监听 signal_attack_anim（豌豆没有，用 timeout 间接看 timer 是否重启）
	var fired := [false]
	t.timeout.connect(func(): fired[0] = true)
	for i in 30:
		await get_tree().physics_frame
	print("0.3s 后 攻击触发=", fired[0], " 计时器在跑=", not t.is_stopped())
	get_tree().quit()
