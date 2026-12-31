extends "res://test/workshop_test_tree.gd"
## 全部快捷键通过视口派发，覆盖场景、弹窗、焦点控件与编辑器之间的事件传递。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const COUNTER := Vector2i(4, 3)
const DELAY := Vector2i(9, 3)
const GATE := Vector2i(12, 6)
const TARGET := Vector2i(13, 2)
var lab
var store
var folder: String


func _initialize() -> void:
	_run.call_deferred()


func _settle() -> void:
	await process_frame
	await process_frame


func _launch() -> void:
	store = Store.new(folder)
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	await _settle()
	assert(lab.store == store and lab.shelf._path(1).get_base_dir() == folder.path_join("blueprints"))


func _key(code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		event.ctrl_pressed = ctrl
		if code == KEY_Z and down and not ctrl:
			event.unicode = "z".unicode_at(0)
		root.push_input(event, true)


func _button(at: Vector2i, down: bool, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = lab.ground.get_global_transform_with_canvas() * (Vector2(at) * 80 + Vector2(40, 40))
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event, true)


func _click(at: Vector2i, right := false) -> void:
	_button(at, true, right)
	_button(at, false, right)


func _walk(route: String) -> void:
	for letter in route:
		var dir := Vector2i.RIGHT if letter == "R" else Vector2i.LEFT
		var dest: Vector2i = lab.cell + dir
		lab._step(dir)
		assert(lab.walk != null and lab.walk.is_running())
		await lab.walk.finished
		await process_frame
		assert(lab.cell == dest and lab.rules.player == dest)


func _play() -> void:
	lab._command("demo8")
	await _settle()
	assert(lab.example == 8 and lab.cell == Vector2i(2, 6))
	assert(lab.objects[COUNTER] == "count_g" and lab.objects[DELAY] == "delay_b")
	var original: String = store.encode(lab._snapshot())
	assert(original.begins_with("GARDEN3."))
	await _walk("RRLRLR")
	assert(lab.rules.steps == 6 and lab.cell == Vector2i(4, 6))
	assert(lab.rules.logic_at(COUNTER).value == 3 and lab.rules.logic_at(COUNTER).active)
	assert(lab.rules.logic_at(DELAY).value == 0 and not lab.rules.gate_open(GATE))
	await _walk("RR")
	assert(lab.rules.logic_at(DELAY).active and lab.rules.gate_open(GATE))
	_key(KEY_Z)
	assert(lab.rules.steps == 8 and lab.cell == Vector2i(6, 6) and lab.rules.gate_open(GATE))
	_key(KEY_Z, true)
	assert(lab.rules.steps == 7 and lab.cell == Vector2i(5, 6))
	assert(lab.rules.logic_at(DELAY).value == 1 and not lab.rules.gate_open(GATE))
	assert(lab.rules.logic_at(COUNTER).value == 3)
	_key(KEY_Z, true)
	_key(KEY_Z, true)
	assert(lab.rules.steps == 5 and lab.cell == Vector2i(3, 6))
	assert(lab.rules.logic_at(COUNTER).value == 2 and lab.rules.logic_at(DELAY).value == 0)
	await _walk("RRR")
	assert(lab.rules.logic_at(DELAY).value == 2 and lab.rules.gate_open(GATE))
	assert(store.encode(lab._snapshot()) == original)
	lab._command("demo6")
	await _settle()
	assert(lab.example == 6 and lab.cell == Vector2i(1, 4))
	await _walk("RRR")
	assert(lab.ui.channel_lights[0].text == "1 号输入 1/2")
	assert(lab.ui.channel_lights[1].text == "2 号门 1/2")
	assert(lab.rules.logic_at(Vector2i(3,6)).active and not lab.rules.logic_at(Vector2i(8,6)).active)
	await _walk("RRRRRRRRR")
	assert(lab.rules.won and lab.dialog.visible and lab.dialog.page == "won")
	_key(KEY_Z)
	assert(lab.rules.won and lab.dialog.visible and lab.rules.steps == 12)
	_key(KEY_Z, true)
	assert(not lab.dialog.visible and not lab.rules.won and lab.rules.steps == 11)
	assert(lab.cell == Vector2i(12, 4) and lab.cell == lab.rules.player)
	await _walk("R")
	assert(lab.rules.won and lab.dialog.visible)
	_key(KEY_Z, true)


func _edit() -> void:
	lab._command("demo8")
	lab._change_mode()
	await _settle()
	assert(lab.editing and lab.example == 8 and lab.past.is_empty())
	# 金线用于计数输入和延时输出，合并会造成回路。
	var original: Dictionary = lab.wires.duplicate()
	lab._command("wire1")
	lab._command("autowire")
	assert(lab.past.is_empty() and lab.wires == original and lab.ui.hint.text.contains("环路"))
	lab._command("brush")
	_key(KEY_L)
	assert(lab.ui.brush == "and_g" and lab.ui.object_mode)
	_key(KEY_X)
	assert(lab.ui.brush == "and_b")
	await _settle()
	_click(DELAY)
	assert(lab.objects[DELAY] == "and_b" and lab.past.size() == 1)
	_key(KEY_Z)
	assert(lab.objects[DELAY] == "and_b" and lab.past.size() == 1)
	_key(KEY_Z, true)
	assert(lab.objects[DELAY] == "delay_b" and lab.past.is_empty() and lab.example == 8)
	_key(KEY_Y, true)
	assert(lab.objects[DELAY] == "and_b" and lab.past.size() == 1)
	lab.ui.choose("latch_g")
	_click(COUNTER)
	await _settle()
	assert(lab.objects[COUNTER] == "latch_g" and lab.past.size() == 2)
	assert(lab.edit_rules.logic_at(COUNTER).error.is_empty())
	assert(lab.edit_rules.logic_at(DELAY).error.is_empty())
	_click(COUNTER, true)
	await _settle()
	assert(not lab.objects.has(COUNTER) and lab.wires[COUNTER] == 3)
	assert(lab.edit_rules.logic_at(COUNTER).is_empty() and not lab.edit_rules.logic_at(DELAY).error.is_empty())
	_key(KEY_Z, true)
	await _settle()
	assert(lab.past.size() == 2 and lab.objects[COUNTER] == "latch_g")
	assert(lab.edit_rules.logic_at(DELAY).error.is_empty())


func _file_plan() -> Array:
	lab._command("select")
	_button(COUNTER, true)
	_button(Vector2i(9, 6), false)
	assert(lab.ui.tool == "paste" and lab.copied.size == Vector2i(6, 4))
	var original: Array = lab.copied.cells.duplicate(true)
	_key(KEY_R)
	assert(lab.copied.size == Vector2i(4, 6))
	var rotated: Array = lab.copied.cells.duplicate(true)
	assert(rotated[0] == [Vector2i.ZERO, "m", false, "plate1", 1])
	assert(rotated[3] == [Vector2i(3, 0), "k", false, "latch_g", 3])
	assert(rotated[23] == [Vector2i(3, 5), "k", false, "and_b", 3])
	lab._command("reset_stamp")
	assert(lab.copied.cells == original and lab.copied.size == Vector2i(6, 4))
	_key(KEY_R)
	assert(lab.copied.cells == rotated and lab.past.size() == 2)
	lab._command("file_plan")
	await _settle()
	var field: LineEdit = lab.dialog.field
	field.text = ""
	field.grab_focus()
	assert(field.has_focus())
	_key(KEY_Z)
	assert(field.text == "z" and lab.past.size() == 2 and lab.dialog.visible)
	field.text = "双线锁存门"
	lab._command("write_plan1")
	assert(not lab.dialog.visible and lab.shelf.load_slot(1).cells == rotated)
	return rotated


func _save_map() -> String:
	var code: String = store.encode(lab._snapshot())
	assert(code.begins_with("GARDEN3.") and store.decode(code).objects == lab.objects)
	assert(lab._flush() and store.encode(store.load_slot(0)) == code)
	lab._command("save")
	lab._command("slot3")
	lab._command("write")
	assert(not lab.dialog.visible and store.encode(store.load_slot(3)) == code)
	return code


func _reopen(rotated: Array, code: String) -> void:
	lab.queue_free()
	await process_frame
	await _launch()
	lab._command("library")
	lab._command("open3")
	await _settle()
	assert(lab.editing and store.encode(lab._snapshot()) == code)
	assert(lab.objects[COUNTER] == "latch_g" and lab.objects[DELAY] == "and_b")
	lab._command("plans")
	lab._command("use_plan1")
	await _settle()
	assert(lab.ui.tool == "paste" and lab.copied.cells == rotated)
	_click(TARGET)
	await _settle()
	var first := TARGET + Vector2i(3, 0)
	var second := TARGET + Vector2i(3, 5)
	assert(lab.past.size() == 1 and lab.objects[TARGET] == "plate1")
	assert(lab.objects[first] == "latch_g" and lab.objects[second] == "and_b")
	assert(lab.wires[first] == 3 and lab.wires[second] == 3)
	assert(lab.edit_rules.logic_at(second).error.is_empty())
	assert(lab.edit_rules.distance_at(second, 2) == 5)
	_key(KEY_Z, true)
	assert(store.encode(lab._snapshot()) == code and lab.past.is_empty())
	_key(KEY_Y, true)
	assert(lab.objects[second] == "and_b" and lab.past.size() == 1)
	_key(KEY_Z, true)
	assert(store.encode(lab._snapshot()) == code)
	lab._change_mode()
	await _walk("RR")
	assert(lab.rules.logic_at(COUNTER).active and lab.rules.logic_at(DELAY).active)
	assert(lab.rules.gate_open(GATE))
	_key(KEY_Z, true)
	assert(not lab.rules.logic_at(COUNTER).active and not lab.rules.gate_open(GATE))
	assert(lab._flush())


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_logic_editor_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	await _launch()
	await _play()
	await _edit()
	var rotated: Array = await _file_plan()
	var code := _save_map()
	await _reopen(rotated, code)
	var plan: String = lab.shelf._path(1)
	lab.queue_free()
	await process_frame
	for path: String in [store._path(0), store._path(3), plan]:
		assert(path.get_base_dir() in [folder, folder.path_join("blueprints")])
		for suffix in ["", ".tmp", ".bak"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(path + suffix)
	DirAccess.remove_absolute(folder.path_join("blueprints"))
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_LOGIC_EDITOR_OK")
	quit()
