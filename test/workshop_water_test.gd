extends "res://test/workshop_test_tree.gd"
## 深水格的编辑、预览、浮桥动画中断、重试和跨关隔离。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const Stamp := preload("res://scripts/plant_walk/workshop_stamp.gd")
var lab
var store


func _initialize() -> void:
	_run.call_deferred()


func _capture() -> String:
	var code: String = store.encode(lab._snapshot())
	assert(not code.is_empty(),store.error)
	return code


func _place(what: String, tile: Vector2i) -> void:
	lab.ui.choose(what)
	lab.stroke_started = false
	lab.erasing = false
	lab._paint(tile)


func _click(tile: Vector2i) -> void:
	var at: Vector2 = lab.ground.get_global_transform_with_canvas() * (Vector2(tile)*80+Vector2(40,40))
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)


func _test_editor() -> void:
	lab._load_map({"name":"河畔试验","rows":PackedStringArray([
		"ggggggggg","ggggggggg","ggggggggg","ggggggggg","ggggggggg","ggggggggg","ggggggggg"]),
		"walls":[Vector2i(1,1)],"spawn":Vector2i(4,1),
		"objects":{Vector2i(4,2):"box",Vector2i(4,5):"goal"}},-1,true)
	await process_frame
	var initial := _capture()
	for tile in [Vector2i(1,1),Vector2i(4,1),Vector2i(4,2),Vector2i(4,5)]:
		_place("D",tile)
	assert(_capture()==initial and lab.past.is_empty())
	lab._command("fill")
	_click(Vector2i(2,2))
	assert(lab.ground.at(Vector2i(2,2))=="D")
	assert(lab.ground.at(Vector2i(1,1))=="g" and lab.ground.at(Vector2i(4,1))=="g")
	assert(lab.ground.at(Vector2i(4,2))=="g" and lab.ground.at(Vector2i(4,5))=="g")
	assert(lab.past.size()==1 and not _capture().is_empty())
	lab._history(false)
	assert(_capture()==initial)
	lab._command("rect")
	lab.drag_tool = "rect"
	lab._finish_rect(Rect2i(0,3,9,1))
	lab._release()
	lab._command("brush")
	var river := _capture()
	assert(river!=initial and lab.past.size()==1)
	var water := Vector2i(4,3)
	for key in ["#","spawn","box","goal","plate1","gate2","lever1"]:
		_place(key,water)
		assert(_capture()==river and lab.past.size()==1)
	var deep := {"size":Vector2i.ONE,"cells":[[Vector2i.ZERO,"D",false,""]]}
	var box := {"size":Vector2i.ONE,"cells":[[Vector2i.ZERO,"g",false,"box"]]}
	lab._begin_stamp(deep,Vector2i.ZERO)
	lab._paste(lab.spawn)
	lab._command("paste_layer")
	assert(lab.paste_layer==Stamp.Layer.GROUND)
	lab._paste(Vector2i(4,2))
	lab._begin_stamp(box,Vector2i.ZERO)
	lab._command("paste_layer")
	lab._command("paste_layer")
	assert(lab.paste_layer==Stamp.Layer.BUILDINGS)
	lab._paste(water)
	assert(_capture()==river and lab.past.size()==1)
	assert(lab._flush() and store.encode(store.load_slot(0))==river)
	lab._change_mode()
	lab._step(Vector2i.DOWN)
	await lab.walk.finished
	assert(lab.props._bridges[water].direction==Vector2i.DOWN)
	assert(lab.rules.bridges.has(water) and not lab.rules.boxes.has(Vector2i(4,2)))
	assert(_capture()==river)
	lab._step(Vector2i.DOWN)
	await lab.walk.finished
	assert(lab.cell==water)
	lab._change_mode()
	assert(lab.props._bridges.is_empty() and lab.props._boxes.has(Vector2i(4,2)))
	assert(_capture()==river)
	print("WORKSHOP_WATER_EDITOR_OK")


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name()=="Windows" else "/tmp"
	assert(temp.is_absolute_path())
	var directory := temp.path_join("garden_water_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(directory))
	store = Store.new(directory)
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	await process_frame
	await process_frame
	assert(save_timer_stopped)
	lab._command("demo3")
	var source := _capture()
	var river := Vector2i(6,4)
	var start := Vector2i(5,4)
	for action in ["backstep","retry","edit","change"]:
		lab._step(Vector2i.RIGHT)
		assert(lab.props._bridges.has(river) and lab.rules.bridges.has(river))
		assert(not lab.props._boxes.has(start) and _capture()==source)
		if action=="backstep":
			await process_frame
			assert(is_instance_valid(lab.props._bridges[river]._cargo))
		elif action=="retry":
			await lab.walk.finished
		if action=="change":
			lab._command("demo4")
			assert(lab.props._bridges.is_empty() and lab.rules.bridges.is_empty())
			lab._command("demo3")
		else:
			lab._command(action)
		if action=="edit":
			assert(lab.editing and lab.props._bridges.is_empty() and lab.props._boxes.has(start))
			lab._change_mode()
		assert(lab.props._bridges.is_empty() and lab.rules.bridges.is_empty())
		assert(lab.props._boxes.has(start) and lab.rules.boxes.has(start))
		assert(_capture()==source)
	lab._step(Vector2i.RIGHT)
	for i in 30:
		await process_frame
	var bridge = lab.props._bridges[river]
	assert(bridge._deck.visible and not is_instance_valid(bridge._cargo) and not is_instance_valid(bridge._splash))
	assert(bridge.direction==Vector2i.RIGHT and _capture()==source)
	lab._backstep()
	assert(not is_instance_valid(bridge) and lab.rules.steps==0)
	print("WORKSHOP_SPLASH_RESET_OK")
	await _test_editor()
	lab.queue_free()
	await process_frame
	for ext in ["",".tmp",".bak"]:
		var path: String = store._path(0)+ext
		assert(path.get_base_dir()==directory)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(directory)
	print("WORKSHOP_WATER_OK")
	quit()
