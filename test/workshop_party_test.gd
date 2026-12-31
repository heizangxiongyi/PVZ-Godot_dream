extends "res://test/workshop_test_tree.gd"
## 在独立地图和存档中验证编队、冰面与火球。示范地图调整不影响本测试。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const DEFAULT := ["pea", "ice", "fire", "melon"]
const START := Vector2i(7, 4)
const DEEP := Vector2i(8, 4)
const FAR := Vector2i(9, 4)
const GREEN := Vector2i(10, 4)
const DRY := Vector2i(4, 4)
const WALL := Vector2i(5, 4)
var lab
var store: Store
var folder: String
var shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _settle() -> void:
	await process_frame
	await process_frame


func _key(code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = down
		root.push_input(event, true)


func _screen(at: Vector2i) -> Vector2:
	var point: Vector2 = lab.ground.get_global_transform_with_canvas() * (Vector2(at) * 80 + Vector2(40, 40))
	assert(root.get_visible_rect().has_point(point) and lab._point(point) == at)
	return point


func _click(at: Vector2i, right := false) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = _screen(at)
		event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _record_shot(node: Node) -> void:
	if node.scene_file_path.ends_with("bullet_006_pea_fire.tscn"):
		shots += 1


func _shoot(at: Vector2i) -> void:
	assert(not lab.editing and not lab.dialog.visible and lab.cast.active == "fire")
	if not lab.cast.child_entered_tree.is_connected(_record_shot):
		lab.cast.child_entered_tree.connect(_record_shot)
	var previous := shots
	var aim := InputEventMouseMotion.new()
	aim.position = _screen(at)
	root.push_input(aim, true)
	for i in 8:
		await process_frame
	_click(at)
	# 包含飞行和燃烧过程，不检查某一帧的动画进度。
	await create_timer(3.0).timeout
	assert(shots > previous, "鼠标点击未实际发射火球")


func _step(dir: Vector2i) -> void:
	var dest: Vector2i = lab.cell + dir
	assert(lab.rules.can_step(dir))
	lab._step(dir)
	assert(lab.walk != null and lab.walk.is_running())
	await lab.walk.finished
	await process_frame
	assert(lab.cell == dest and lab.rules.player == dest)


func _open(slot: int) -> void:
	lab._command("library")
	lab._command("open" + str(slot))
	await _settle()
	assert(lab.editing and not lab.dialog.visible and lab.spawn == START)
	assert(store.encode(lab._snapshot()) == store.encode(store.load_slot(slot)))


func _toggle() -> void:
	var was_editing: bool = lab.editing
	_key(KEY_E)
	await _settle()
	assert(lab.editing != was_editing and not lab.dialog.visible)


func _setup() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_party_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	store = Store.new(folder)
	var rows := PackedStringArray()
	for y in 9:
		rows.append("g".repeat(15))
	var board := {"name":"草地试射", "spawn":START, "rows":rows, "walls":[], "objects":{}}
	assert(store.save_slot(1,board), store.error)
	board.name = "冰面折返"
	board.rows[3] = "gggggggpDgggggg"
	board.rows[4] = "ggggggPpDDggggg"
	board.rows[5] = "gggggggPggggggg"
	assert(store.save_slot(2,board), store.error)
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	await _settle()
	assert(lab.store == store and lab.party == DEFAULT)


func _shortcuts_and_editor() -> void:
	await _open(1)
	await _toggle()
	var original := store.encode(lab._snapshot())
	for slot in [1, 2, 3, 0]:
		_key([KEY_1, KEY_2, KEY_3, KEY_4][slot])
		await _settle()
		assert(lab.cast.active == DEFAULT[slot] and lab.rules.steps == 0)
	_key(KEY_Q)
	await _settle()
	assert(lab.dialog.visible and lab.dialog.page == "party")
	_key(KEY_ESCAPE)
	await _settle()
	assert(not lab.dialog.visible and not lab.editing and lab.party == DEFAULT)
	assert(store.encode(lab._snapshot()) == original)
	await _toggle()
	var active: String = lab.cast.active
	# 编辑时数字键仍归导线工具。切人和编队不应写入地形撤销栈。
	_key(KEY_C)
	_key(KEY_2)
	assert(lab.ui.tool == "wire" and lab.ui.wire_channel == 2)
	_key(KEY_1)
	assert(lab.ui.wire_channel == 1 and lab.cast.active == active and lab.past.is_empty())
	lab._command("brush")
	lab.ui.choose("bush")
	_click(GREEN)
	lab.ui.choose("dry_bush")
	_click(DRY)
	lab.ui.choose("#")
	_click(WALL)
	assert(lab.objects.get(GREEN) == "bush" and lab.objects.get(DRY) == "dry_bush")
	assert(lab.walls.has_wall(WALL) and lab.past.size() == 3)
	_key(KEY_Z, true)
	assert(not lab.walls.has_wall(WALL) and lab.objects.size() == 2)
	lab._history(true)
	assert(lab.walls.has_wall(WALL))
	lab._command("save")
	lab._command("slot3")
	lab._command("write")
	assert(not lab.dialog.visible and not lab.dirty)
	var saved := store.load_slot(3)
	assert(saved.objects == lab.objects and saved.walls == [WALL] and not saved.has("party"))
	assert(store.encode(saved).begins_with("GARDEN5."))


func _ice() -> void:
	await _open(2)
	await _toggle()
	_key(KEY_1)
	_key(KEY_R)
	await _settle()
	assert(lab.cell == START and lab.rules.ice.is_empty() and not lab.rules.can_step(Vector2i.RIGHT))
	var original := store.encode(lab._snapshot())
	lab._select_slot(1)
	await _settle()
	assert(lab.cast.active == "ice" and lab.rules.steps == 0 and lab.cell == START)
	assert(lab.rules.ice.size() == 5 and not lab.rules.ice.has(DEEP + Vector2i.UP))
	for pos: Vector2i in [START, START + Vector2i.LEFT, DEEP, START + Vector2i.UP, START + Vector2i.DOWN]:
		assert(lab.rules.ice.has(pos))
	# 右移后左侧水格离开十字范围，折返时应重新计时，不能叠到三秒以上。
	await _step(Vector2i.RIGHT)
	assert(lab.rules.ice.has(FAR))
	await create_timer(1.0).timeout
	var before: float = lab.rules.ice[START + Vector2i.LEFT]
	await _step(Vector2i.LEFT)
	var after: float = lab.rules.ice[START + Vector2i.LEFT]
	assert(after > before and after <= 3.0)
	_key(KEY_1)
	await _settle()
	assert(lab.cast.active == "pea" and lab.rules.ice.has(DEEP))
	await _step(Vector2i.RIGHT)
	await create_timer(3.5).timeout
	assert(lab.rules.ice.is_empty() and lab.cell == START and lab.rules.player == START)
	assert(not lab.rules.can_step(Vector2i.RIGHT) and lab.rules.steps == 3)
	_key(KEY_R)
	await _settle()
	assert(lab.rules.steps == 0 and lab.rules.ice.is_empty())
	_key(KEY_2)
	await _settle()
	await _step(Vector2i.RIGHT)
	assert(lab.rules.ice.has(FAR))
	_key(KEY_Z, true)
	assert(lab.cell == START and lab.rules.steps == 0 and not lab.rules.ice.has(FAR))
	assert(lab.rules.ice.has(DEEP))
	_key(KEY_1)
	_key(KEY_R)
	await _settle()
	assert(lab.rules.ice.is_empty() and store.encode(lab._snapshot()) == original)
	_key(KEY_2)
	await _settle()
	assert(lab.rules.ice.has(DEEP))


func _fire() -> void:
	# 从尚有冰层的地图切换到已保存的射击场。
	await _open(3)
	await _toggle()
	assert(lab.rules.ice.is_empty() and lab.rules.ashes.is_empty() and lab.rules.steps == 0)
	assert(lab.objects.get(GREEN) == "bush" and lab.objects.get(DRY) == "dry_bush")
	assert(lab.walls.has_wall(WALL) and lab.rules.blocks_shot(WALL))
	var original := store.encode(lab._snapshot())
	lab._select_slot(2)
	await _settle()
	# 发射动画尚未出手时撤回刚才的一步，不应留下延迟火球。
	await _step(Vector2i.LEFT)
	_click(GREEN)
	_key(KEY_Z,true)
	await create_timer(2.0).timeout
	assert(lab.cell == START and not lab.rules.burning.has(GREEN) and not lab.rules.ashes.has(GREEN))
	await _shoot(GREEN)
	assert(lab.rules.ashes.has(GREEN) and not lab.rules.blocks_shot(GREEN))
	assert(lab.objects[GREEN] == "bush" and store.encode(lab._snapshot()) == original)
	await _shoot(DRY)
	assert(lab.rules.ashes.size() == 1 and lab.rules.burning.is_empty() and lab.rules.blocks_shot(DRY))
	# 被墙挡下的射击不能多占一次撤销。
	_key(KEY_Z, true)
	assert(lab.rules.ashes.is_empty() and lab.rules.blocks_shot(GREEN) and lab.rules.steps == 0)
	await _toggle()
	lab.ui.choose("#")
	_click(WALL, true)
	assert(not lab.walls.has_wall(WALL))
	await _toggle()
	_key(KEY_3)
	await _settle()
	# 同一发射点和同一目标，拆墙后能点燃干灌木。
	await _shoot(DRY)
	assert(lab.rules.ashes.has(DRY) and not lab.rules.blocks_shot(DRY))
	_key(KEY_R)
	await _settle()
	assert(lab.rules.ashes.is_empty() and lab.rules.burning.is_empty() and lab.rules.blocks_shot(DRY))
	assert(store.encode(store.load_slot(3)) == original and lab._flush())


func _run() -> void:
	await _setup()
	await _shortcuts_and_editor()
	await _ice()
	await _fire()
	await _stop_test_sounds()
	lab.queue_free()
	await process_frame
	for base: String in [store._path(0), store._path(1), store._path(2), store._path(3), folder.path_join(Store.PARTY_FILE)]:
		for suffix in ["", ".bak", ".tmp"]:
			var path: String = base + suffix
			assert(path.get_base_dir() == folder)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_PARTY_OK")
	quit()
