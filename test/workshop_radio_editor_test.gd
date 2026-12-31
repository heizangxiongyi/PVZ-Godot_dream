extends "res://test/workshop_test_tree.gd"
## 用独立的地图和图纸存档验证无线设备，按钮、取样、改档和撤销通过视口派发。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const Props := preload("res://scripts/plant_walk/workshop_props.gd")
const TX := Vector2i(4, 4)
const RX := Vector2i(11, 5)
const PLATE := Vector2i(4, 5)
const GATE := Vector2i(10, 5)
const TARGET := Vector2i(0, 1)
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


func _button(at: Vector2i, down: bool, right := false, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = lab.ground.get_global_transform_with_canvas() * (Vector2(at) * 80 + Vector2(40, 40))
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event, true)


func _click(at: Vector2i, right := false, shift := false) -> void:
	_button(at, true, right, shift)
	_button(at, false, right, shift)


func _step(dir: Vector2i) -> void:
	var dest: Vector2i = lab.cell + dir
	lab._step(dir)
	assert(lab.walk != null and lab.walk.is_running())
	await lab.walk.finished
	await process_frame
	assert(lab.cell == dest and lab.rules.player == dest)


func _device(at: Vector2i, band: int, active: bool, fault := false) -> void:
	var info: Dictionary = lab.rules.radio_at(at)
	assert(info.band == band and info.tx == lab.objects[at].begins_with("tx_"))
	assert(info.active == active and (not info.error.is_empty()) == fault)
	var sprite: Sprite2D = lab.props._fixtures[at]
	assert(sprite.get_meta("radio_state") == Vector2i(int(active), int(fault)))
	assert(sprite.get_meta("active") == active and sprite.texture != null)
	assert((sprite.texture == Props.icon(lab.objects[at])) == (not active and not fault))


func _play() -> void:
	lab._command("demo9")
	await _settle()
	assert(lab.example == 9 and lab.map_title == "隔岸传信" and lab.cell == Vector2i(2, 5))
	assert(lab.objects[PLATE] == "plate1" and lab.objects[GATE] == "gate2")
	assert(lab.objects[TX] == "tx_06" and lab.objects[RX] == "rx_06")
	assert(not lab.rules.pressed(PLATE) and not lab.rules.gate_open(GATE))
	_device(TX, 6, false)
	_device(RX, 6, false)
	var original: String = store.encode(lab._snapshot())
	assert(original.begins_with("GARDEN4."))
	await _step(Vector2i.RIGHT)
	assert(lab.rules.boxes.has(PLATE) and lab.rules.pressed(PLATE) and lab.rules.gate_open(GATE))
	_device(TX, 6, true)
	_device(RX, 6, true)
	_key(KEY_Z)
	assert(lab.rules.steps == 1 and lab.cell == Vector2i(3, 5) and lab.rules.gate_open(GATE))
	_key(KEY_Z, true)
	assert(lab.rules.steps == 0 and lab.cell == lab.spawn and lab.rules.boxes.has(Vector2i(3, 5)))
	assert(not lab.rules.pressed(PLATE) and not lab.rules.gate_open(GATE))
	_device(TX, 6, false)
	_device(RX, 6, false)
	assert(store.encode(lab._snapshot()) == original)


func _bands() -> void:
	# 两扇门都属 1 号，只有对应档位的信号可以开门。
	lab._command("demo10")
	await _settle()
	assert(lab.example == 10 and lab.cell == Vector2i(1, 6))
	var first := Vector2i(6, 6)
	var second := Vector2i(12, 3)
	assert(lab.objects[first] == "gate1" and lab.objects[second] == "gate1")
	assert(not lab.rules.gate_open(first) and not lab.rules.gate_open(second))
	for i in 8:
		await _step(Vector2i.RIGHT)
	assert(lab.cell == Vector2i(9, 6) and lab.rules.pressed(Vector2i(3, 6)))
	assert(lab.rules.gate_open(first) and not lab.rules.gate_open(second))
	_device(Vector2i(3, 5), 3, true)
	_device(Vector2i(5, 6), 3, true)
	_device(Vector2i(10, 5), 12, false)
	_device(Vector2i(11, 3), 12, false)
	await _step(Vector2i.UP)
	assert(lab.rules.pressed(Vector2i(9, 5)) and lab.rules.gate_open(first) and lab.rules.gate_open(second))
	_device(Vector2i(10, 5), 12, true)
	_device(Vector2i(11, 3), 12, true)
	_key(KEY_Z, true)
	assert(lab.rules.gate_open(first) and not lab.rules.gate_open(second))
	_device(Vector2i(11, 3), 12, false)


func _click_button(btn: Button) -> void:
	assert(btn.is_visible_in_tree() and root.get_visible_rect().encloses(btn.get_global_rect()))
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = btn.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func _edit() -> void:
	lab._command("demo9")
	lab._change_mode()
	await _settle()
	assert(lab.editing and lab.example == 9 and lab.past.is_empty())
	_key(KEY_T)
	await _settle()
	assert(lab.ui.radio_mode and lab.ui.object_mode)
	var radio = lab.ui.radio
	assert(radio.bands.size() == 16 and radio.devices.size() == 2)
	_click_button(radio.bar.get_child(-1))
	await _settle()
	assert(lab.dialog.visible and lab.dialog.page == "radio_help")
	lab._command("close")
	await _settle()
	for number in range(1,17):
		_click_button(radio.bands[number-1])
		_click_button(radio.devices[1])
		assert(lab.ui.brush == "rx_%02d" % number)
		_click_button(radio.devices[0])
		assert(lab.ui.brush == "tx_%02d" % number)
		assert(lab.past.is_empty())
	_key(KEY_BRACKETRIGHT)
	assert(lab.ui.brush == "tx_01")
	_key(KEY_BRACKETLEFT)
	assert(lab.ui.brush == "tx_16")
	# 设备的 1/2/11/12 档不能被误认成 1/2 号有线端点。
	var endpoints := {TX:"tx_01", RX:"rx_12", GATE:"gate2", PLATE:"plate1"}
	assert(lab.Wiring.endpoints(endpoints,1) == [PLATE])
	assert(lab.Wiring.endpoints(endpoints,2) == [GATE])
	_click(RX, false, true)
	assert(lab.ui.brush == "rx_06" and lab.past.is_empty())
	_key(KEY_BRACKETRIGHT)
	assert(lab.ui.brush == "rx_07" and lab.objects[RX] == "rx_06")
	_click(RX)
	await _settle()
	assert(lab.objects[RX] == "rx_07" and lab.past.size() == 1)
	assert(not lab.edit_rules.radio_at(RX).error.is_empty())
	assert(lab.props._fixtures[RX].texture == Props.icon("rx_07"))
	_key(KEY_Z)
	assert(lab.objects[RX] == "rx_07" and lab.past.size() == 1)
	lab._change_mode()
	await _settle()
	_device(TX, 6, false, true)
	_device(RX, 7, false, true)
	await _step(Vector2i.RIGHT)
	# 产生器仍可读到本地压板，错档的接收器与闸门不应亮起。
	assert(lab.rules.pressed(PLATE) and not lab.rules.gate_open(GATE))
	_device(TX, 6, true, true)
	_device(RX, 7, false, true)
	lab._change_mode()
	await _settle()
	assert(lab.props._fixtures[TX].get_meta("radio_state") == Vector2i.ZERO)
	assert(lab.props._fixtures[RX].get_meta("radio_state") == Vector2i.ZERO)
	_key(KEY_Z, true)
	await _settle()
	assert(lab.objects[RX] == "rx_06" and lab.example == 9 and lab.past.is_empty())
	assert(lab.edit_rules.radio_at(RX).error.is_empty())
	_key(KEY_BRACKETLEFT)
	assert(lab.ui.brush == "rx_06")
	_click(RX, true)
	await _settle()
	assert(not lab.objects.has(RX) and not lab.props._fixtures.has(RX))
	assert(not lab.edit_rules.radio_at(TX).error.is_empty())
	_key(KEY_Z, true)
	lab.ui.choose("rx_16")
	assert(lab.ui.brush == "rx_16" and lab.ui.radio_mode)
	_click(RX)
	assert(lab.objects[RX] == "rx_16" and lab.props._fixtures[RX].texture == Props.icon("rx_16"))
	_key(KEY_Z, true)
	await _settle()
	assert(lab.objects[RX] == "rx_06" and lab.past.is_empty())


func _file_plan() -> Array:
	lab._command("select")
	_button(TX, true)
	_button(RX, false)
	assert(lab.ui.tool == "paste" and lab.copied.size == Vector2i(8, 2))
	_key(KEY_R)
	assert(lab.copied.size == Vector2i(2, 8))
	var rotated: Array = lab.copied.cells.duplicate(true)
	assert(rotated[0][3] == "plate1" and rotated[1][3] == "tx_06")
	assert(rotated[12][3] == "gate2" and rotated[14][3] == "rx_06")
	lab._command("file_plan")
	await _settle()
	lab.dialog.field.text = "六档收发机"
	lab._command("write_plan1")
	assert(not lab.dialog.visible and lab.shelf.load_slot(1).cells == rotated)
	assert(FileAccess.get_file_as_string(lab.shelf._path(1)).begins_with("BLUEPRINT4."))
	return rotated


func _save_map() -> String:
	var code: String = store.encode(lab._snapshot())
	assert(code.begins_with("GARDEN4.") and store.decode(code).objects == lab.objects)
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
	assert(lab.objects[TX] == "tx_06" and lab.objects[RX] == "rx_06")
	lab._command("plans")
	lab._command("use_plan1")
	await _settle()
	assert(lab.ui.tool == "paste" and lab.copied.cells == rotated)
	_click(TARGET)
	await _settle()
	var tx := TARGET + Vector2i.RIGHT
	var gate := TARGET + Vector2i(0, 6)
	var rx := TARGET + Vector2i(0, 7)
	assert(lab.past.size() == 1 and lab.objects[TARGET] == "plate1")
	assert(lab.objects[tx] == "tx_06" and lab.objects[gate] == "gate2" and lab.objects[rx] == "rx_06")
	assert(lab.edit_rules.radio_at(tx).error.is_empty() and lab.edit_rules.radio_at(rx).error.is_empty())
	assert(lab.props._fixtures[tx].texture == Props.icon("tx_06"))
	assert(lab.props._fixtures[rx].texture == Props.icon("rx_06"))
	_key(KEY_Z, true)
	assert(store.encode(lab._snapshot()) == code and lab.past.is_empty())
	_key(KEY_Y, true)
	assert(lab.objects[rx] == "rx_06" and lab.past.size() == 1)
	_key(KEY_Z, true)
	assert(store.encode(lab._snapshot()) == code)
	lab._change_mode()
	await _step(Vector2i.RIGHT)
	_device(TX, 6, true)
	_device(RX, 6, true)
	assert(lab.rules.gate_open(GATE))
	assert(lab._flush() and store.encode(store.load_slot(0)) == code)


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_radio_editor_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	await _launch()
	await _play()
	await _bands()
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
	assert(not DirAccess.dir_exists_absolute(folder))
	print("WORKSHOP_RADIO_EDITOR_OK")
	quit()
