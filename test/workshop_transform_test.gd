extends "res://test/workshop_test_tree.gd"
## godot --headless --fixed-fps 30 --script res://test/workshop_transform_test.gd
## 六种地形标记非对称的 3×2 源区，每一种地形都有唯一的墙体或机关对应关系。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const SOURCE := Vector2i(2, 2)
const TARGET := Vector2i(10, 4)
const SPAWN := Vector2i(7, 4)
const LAYERS := {"p":"#", "w":"plate2", "l":"gate2", "m":"lever2", "d":"", "c":"box"}
const ORIGINAL := ["pwl", "mdc"]
const CLOCKWISE := ["mp", "dw", "cl"]
const COUNTERCLOCKWISE := ["lc", "wd", "pm"]
var lab
var store


func _initialize() -> void:
	_run.call_deferred()


func _screen(at: Vector2i) -> Vector2:
	return lab.ground.get_global_transform_with_canvas() * (Vector2(at) * 80 + Vector2(40, 40))


func _mouse(at: Vector2i, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = _screen(at)
	e.button_index = button
	e.pressed = down
	root.push_input(e, true)


func _click(at: Vector2i, button := MOUSE_BUTTON_LEFT) -> void:
	_mouse(at, button, true)
	_mouse(at, button, false)


func _key(code: Key, ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.ctrl_pressed = ctrl
	e.pressed = true
	lab._unhandled_input(e)


func _fixture() -> Dictionary:
	var rows := PackedStringArray()
	for y in 9:
		rows.append("g".repeat(15))
	rows[2] = "ggpwlgggggggggg"
	rows[3] = "ggmdcgggggggggg"
	# 目标区预放一堵墙和一个终点，确认粘贴会替换旧层，撤销也能恢复旧层。
	return {"name":"翻转花园", "rows":rows, "walls":[SOURCE, TARGET],
			"spawn":SPAWN, "objects":{
				SOURCE + Vector2i.RIGHT:"plate2", SOURCE + Vector2i(2,0):"gate2",
				SOURCE + Vector2i.DOWN:"lever2", SOURCE + Vector2i(2,1):"box",
				TARGET + Vector2i.DOWN:"goal"}}


func _select() -> void:
	lab._command("select")
	_mouse(SOURCE + Vector2i(2,1), MOUSE_BUTTON_LEFT, true)
	var move := InputEventMouseMotion.new()
	move.position = _screen(SOURCE)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)
	_mouse(SOURCE, MOUSE_BUTTON_LEFT, false)
	_preview(ORIGINAL)


func _preview(expected: Array) -> void:
	assert(lab.ui.tool == "paste")
	assert(lab.copied.size == Vector2i(expected[0].length(), expected.size()))
	var seen := {}
	for item: Array in lab.copied.cells:
		var at: Vector2i = item[0]
		assert(Rect2i(Vector2i.ZERO, lab.copied.size).has_point(at) and not seen.has(at))
		seen[at] = true
		var terrain: String = expected[at.y][at.x]
		var layer: String = LAYERS[terrain]
		assert(item[1] == terrain and item[2] == (layer == "#"))
		assert(item[3] == ("" if layer == "#" else layer))
	assert(seen.size() == 6)


func _placed(at: Vector2i, expected: Array) -> void:
	for y in expected.size():
		for x in expected[y].length():
			var pos := at + Vector2i(x,y)
			var terrain: String = expected[y][x]
			var layer: String = LAYERS[terrain]
			assert(lab.ground.at(pos) == terrain)
			assert(lab.walls.has_wall(pos) == (layer == "#"))
			if layer in ["", "#"]:
				assert(not lab.objects.has(pos))
			else:
				assert(lab.objects.get(pos) == layer)


func _code() -> String:
	var code: String = store.encode(lab._snapshot())
	assert(not code.is_empty(), store.error)
	return code


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	var folder := temp.path_join("garden_transform_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	store = Store.new(folder)
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	lab._load_map(_fixture(), -1, true)
	await process_frame
	var before := _code()
	_select()
	lab._command("rotate")
	_preview(CLOCKWISE)
	_key(KEY_Q)
	_preview(ORIGINAL)
	lab._command("ccw")
	_preview(COUNTERCLOCKWISE)
	_key(KEY_R)
	_preview(ORIGINAL)
	lab._command("flip_h")
	_preview(["lwp","cdm"])
	_key(KEY_H)
	_preview(ORIGINAL)
	lab._command("flip_v")
	_preview(["mdc","pwl"])
	_key(KEY_V)
	_preview(ORIGINAL)
	assert(_code() == before and lab.past.is_empty() and not lab.dirty)
	_click(SOURCE)
	assert(_code() == before and lab.past.is_empty() and not lab.dirty)
	_key(KEY_R)
	_preview(CLOCKWISE)
	_click(Vector2i(14, 4))
	_click(Vector2i(10, 7))
	assert(_code() == before and lab.past.is_empty() and not lab.dirty)
	_click(TARGET, MOUSE_BUTTON_RIGHT)
	assert(lab.editing and lab.ui.tool == "brush")
	_key(KEY_V, true)
	_preview(CLOCKWISE)
	_key(KEY_ESCAPE)
	assert(lab.editing and lab.ui.tool == "brush" and _code() == before)
	_key(KEY_V, true)
	_preview(CLOCKWISE)
	_click(TARGET)
	assert(lab.past.size() == 1 and lab.dirty)
	_placed(SOURCE, ORIGINAL)
	_placed(TARGET, CLOCKWISE)
	var after := _code()
	assert(after != before)
	_click(TARGET)
	assert(_code() == after and lab.past.size() == 1)
	lab._history(false)
	assert(_code() == before and lab.past.is_empty())
	lab._history(true)
	assert(_code() == after and lab.past.size() == 1)
	# 分别让粘贴区的机关和墙体对准出生格，不允许挤占或移动出生点。
	for origin in [SPAWN, SPAWN + Vector2i.LEFT]:
		_key(KEY_V, true)
		_click(origin)
		assert(lab.spawn == SPAWN and not lab.walls.has_wall(SPAWN) and not lab.objects.has(SPAWN))
		if _code() != after:
			lab._history(false)
		assert(_code() == after)
	assert(lab._flush() and store.encode(store.load_slot(0)) == after)
	var restored: Dictionary = store.decode(after)
	assert(not restored.is_empty(), store.error)
	lab._load_map(restored, -1, true)
	_placed(SOURCE, ORIGINAL)
	_placed(TARGET, CLOCKWISE)
	assert(_code() == after and lab.spawn == SPAWN)
	lab.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		var path: String = store._path(0) + suffix
		assert(path.get_base_dir() == folder)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_TRANSFORM_OK")
	quit()
