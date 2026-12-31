extends "res://test/workshop_test_tree.gd"
## 工坊与草坪探路的攻击行为回归。仅使用独立草地、临时存档与实际发射的子弹。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const START := Vector2i(10, 5)
const NATIVE := {
	"pea":"res://scenes/bullet/bullet_001_pea.tscn",
	"ice":"res://scenes/bullet/bullet_002_pea_snow.tscn",
	"fire":"res://scenes/bullet/bullet_006_pea_fire.tscn",
	"cat":"res://scenes/plant_walk/lawn_cattail_spike.tscn",
	"fume":"res://scenes/bullet/bullet_004_fume.tscn",
	"melon":"res://scenes/bullet/bullet_012_melon.tscn",
	"lotus":"res://scenes/bullet/bullet_020_lotus_orb.tscn",
	"coconut":"res://scenes/bullet/bullet_021_coconut.tscn",
}
var lab
var store: Store
var folder: String
var center: Vector2
var last: Node2D
var launches := 0


func _initialize() -> void:
	_run.call_deferred()


func _settle(frames := 4) -> void:
	for i in frames:
		await process_frame


func _collect(node: Node) -> void:
	if node.scene_file_path in NATIVE.values():
		last = node
		launches += 1


func _launch() -> void:
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	await _settle()
	lab._command("open1")
	await _settle()
	lab._change_mode()
	await _settle()
	assert(not lab.editing and lab.cell == START and lab.party == ["pea","ice","fire","melon"])
	lab.cast.child_entered_tree.connect(_collect)
	center = lab.ground.to_global(Vector2(START) * 80.0 + Vector2(40,40))


func _aim(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = lab.get_canvas_transform() * at
	assert(root.get_visible_rect().has_point(event.position))
	root.push_input(event,true)
	await _settle()


func _walk_against_aim(side: int) -> void:
	await _aim(center + Vector2(330 * side,-130))
	var body: Node2D = lab.cast.actors["pea"].body
	assert(signf(body.transform.determinant()) == side)
	var origin: Vector2 = lab.cast.selected_actor.global_position
	lab._step(Vector2i(-side,0))
	assert(lab.walk != null and lab.walk.is_running())
	# 步行动画的首帧和中途都不允许按移动方向反转身体。
	assert(signf(body.transform.determinant()) == side)
	while lab.walk != null and lab.walk.is_running():
		await process_frame
		assert(signf(body.transform.determinant()) == side)
	await _settle(2)
	var dest: Vector2 = lab.cast.selected_actor.global_position
	assert(is_equal_approx(dest.x,origin.x - side * 80.0))


func _button(key: MouseButton, pressed: bool, screen: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = key
	event.pressed = pressed
	event.position = root.get_final_transform() * screen
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _held_fire() -> void:
	# 走实际按键路由，包括连续射击和移至面板后松开。
	assert(lab.camera.zoom.is_equal_approx(Vector2.ONE))
	var aim: Vector2 = lab.get_canvas_transform() * (center + Vector2(280,95))
	var start := launches
	_button(MOUSE_BUTTON_LEFT,true,aim)
	await _settle(58)
	_button(MOUSE_BUTTON_LEFT,false,lab.squad.slots[0].get_global_rect().get_center())
	await _settle(28)
	var stopped := launches
	assert(stopped-start>=2 and not lab.cast._attack_held)
	await _settle(27)
	assert(launches==stopped)
	print("WS_CONTINUOUS_OK ",stopped-start)


func _check_asset(shot: Node2D, id: String) -> void:
	assert(shot.scene_file_path == NATIVE[id],"%s 发射了 %s" % [id,shot.scene_file_path])
	var original := (load(NATIVE[id]) as PackedScene).instantiate() as Node2D
	for path: NodePath in [^".", ^"Body", ^"Body/BulletBody"]:
		if original.has_node(path):
			var expected := original.get_node(path) as Node2D
			var actual := shot.get_node(path) as Node2D
			assert(actual.scale.is_equal_approx(expected.scale), "%s 的 %s 缩放发生变化" % [id,path])
	original.free()


func _fire(id: String, target: Vector2, free_aim := false) -> Node2D:
	var slot: int = lab.party.find(id)
	if slot < 0:
		lab.cast.select(id)
	else:
		lab._select_slot(slot)
	await _aim(target)
	await _settle(6)
	assert(lab.cast.active == id)
	last = null
	assert(lab.cast.fire(target,free_aim), "%s 未进入攻击" % id)
	var timeout := create_timer(4.0)
	while not is_instance_valid(last) and timeout.time_left > 0:
		await process_frame
	assert(is_instance_valid(last), "%s 未产生原生子弹" % id)
	assert(last.get_parent() == lab.cast)
	_check_asset(last,id)
	return last


func _linear() -> void:
	# 光标分处上下两侧，三种豌豆只根据左右方向平射。
	for id: String in ["pea","ice","fire"]:
		var side := -1 if id == "ice" else 1
		var target := center + Vector2(340 * side,170 if id == "fire" else -175)
		var shot := await _fire(id,target)
		assert(shot.direction.is_equal_approx(Vector2(side,0)))
		assert(is_equal_approx(shot.speed,600.0))
		var start := shot.global_position
		if id == "fire":
			lab._select_slot(3)
			assert(lab.cast.active == "melon")
		await physics_frame
		await physics_frame
		await process_frame
		assert(is_instance_valid(shot) and shot.is_inside_tree() and not shot.is_queued_for_deletion())
		assert(is_equal_approx(shot.global_position.y,start.y) and (shot.global_position.x-start.x)*side > 0.0)
	var cat_target := center + Vector2(310,180)
	var spike := await _fire("cat",cat_target)
	var origin: Vector2 = lab.cast.to_global(spike.start_pos)
	assert(spike.direction.dot(origin.direction_to(cat_target)) > 0.9999 and spike.direction.y > 0.2)
	assert(is_equal_approx(spike.speed,600.0))
	await _settle(28)
	var cloud := await _fire("fume",center + Vector2(-370,165),true)
	assert(cloud.direction.is_equal_approx(Vector2.LEFT))
	assert(is_equal_approx(cloud.max_distance,350.0) and is_equal_approx(cloud.speed,900.0))


func _pults() -> void:
	for id: String in ["melon","lotus"]:
		var target := center + (Vector2(337,-170) if id == "melon" else Vector2(-325,185))
		var projectile := await _fire(id,target,id == "lotus")
		var shot := projectile
		assert(shot != null and shot.targets_ground)
		assert(shot.enemy_last_global_pos.is_equal_approx(Vector2(target.x,center.y)))
		var start := shot.global_position
		await physics_frame
		await physics_frame
		await process_frame
		assert(shot.global_position.y < start.y)


func _coconut(free_aim: bool) -> void:
	var target := center + Vector2(320,-165)
	var ball := await _fire("coconut",target,free_aim)
	assert(ball.direction.is_equal_approx(Vector2.RIGHT))
	assert(is_equal_approx(ball.speed,1320.0))
	var end_x: float = ball.get("lawn_end_x")
	if free_aim:
		assert(is_equal_approx(end_x,target.x))
	else:
		assert(end_x > target.x + 100.0)
	var origin := ball.global_position
	var timeout := create_timer(1.5)
	while is_instance_valid(ball) and ball.global_position.x < target.x+90 and timeout.time_left > 0:
		await process_frame
	if free_aim:
		assert(not is_instance_valid(ball) or ball.is_queued_for_deletion())
	else:
		assert(is_instance_valid(ball) and ball.global_position.x > target.x)
		assert(is_equal_approx(ball.global_position.y,origin.y))


func _passives() -> void:
	for id: String in ["leaf","torch","cherry"]:
		lab.cast.select(id)
		await _settle()
		assert(not lab.cast.fire(center))
	assert(not lab.cast.cherry_pot.primed)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.position = lab.get_canvas_transform() * (center + Vector2(190,0))
		click.pressed = down
		root.push_input(click,true)
	await create_timer(1.25).timeout
	assert(lab.cast.cherry_pot.primed and lab.cast.cherry_pot.sprout.visible)


func _close_lab() -> void:
	await _stop_test_sounds()
	lab.queue_free()
	await _settle()


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_attack_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	store = Store.new(folder)
	var rows := PackedStringArray()
	for y in 11:
		rows.append("g".repeat(21))
	assert(store.save_slot(1,{"name":"攻击试场","rows":rows,"spawn":START,"walls":[],"objects":{}}))
	await _launch()
	lab._select_slot(0)
	await _walk_against_aim(1)
	await _walk_against_aim(-1)
	assert(lab.cell == START)
	await _held_fire()
	await _linear()
	await _pults()
	await _coconut(false)
	await _close_lab()
	# 换一个全新场景测试瞄准射击，避免跳过正常装填冷却。
	await _launch()
	await _coconut(true)
	await _passives()
	await _close_lab()
	for path: String in [store._path(0), store._path(1), folder.path_join(Store.PARTY_FILE)]:
		assert(path.get_base_dir() == folder)
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix):
				DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_ATTACK_OK")
	quit()
