extends "res://test/workshop_test_tree.gd"
## 输入与存档回归测试。整个流程使用独立的系统临时目录。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
var lab
var store
var folder: String


func _initialize() -> void:
	_run.call_deferred()


func _mouse(at: Vector2i, button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = lab.ground.get_global_transform_with_canvas() * (Vector2(at)*80+Vector2(40,40))
	e.pressed = down
	root.push_input(e,true)


func _paint(first: Vector2i, last: Vector2i, right := false) -> void:
	var button := MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	_mouse(first,button,true)
	var motion := InputEventMouseMotion.new()
	motion.position = lab.ground.get_global_transform_with_canvas() * (Vector2(last)*80+Vector2(40,40))
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT if right else MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	_mouse(last,button,false)


func _launch():
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	await process_frame


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_edit_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	store = Store.new(folder)
	await _launch()
	lab._command("template")
	assert(lab.editing and lab.ground.dimensions()==Vector2i(25,13))
	assert(not store.encode(lab._snapshot()).is_empty())
	lab._command("new")
	await process_frame
	lab.dialog.field.text = "荷塘机关"
	lab.dialog.cols.get_line_edit().text = "19"
	lab.dialog.rows.get_line_edit().text = "11"
	lab._command("create")
	await process_frame
	assert(lab.editing and lab.ground.dimensions()==Vector2i(19,11))
	assert(lab.walls.blocks.is_empty() and lab.objects.is_empty())
	lab.ui.choose("p")
	lab._command("rect")
	var a := Vector2i(2,2)
	var b := Vector2i(5,4)
	_paint(a,b)
	assert(lab.past.size()==1)
	for x in range(2,6):
		for y in range(2,5):
			assert(lab.ground.at(Vector2i(x,y))=="p")
	lab._history(false)
	assert(lab.ground.at(b)=="g")
	lab._history(true)
	assert(lab.ground.at(b)=="p")
	lab._command("brush")
	lab.ui.choose("#")
	_paint(a,a+Vector2i.RIGHT)
	assert(lab.walls.has_wall(a))
	lab.ui.choose("spawn")
	_paint(a,a)
	assert(lab.spawn!=a)
	_paint(Vector2i(1,1),Vector2i(1,1))
	assert(lab.spawn==Vector2i(1,1))
	lab.ui.choose("box")
	_paint(b,b)
	assert(lab.objects.get(b)=="box")
	lab._command("select")
	_paint(b,a)
	assert(lab.ui.tool=="paste")
	var pos := Vector2i(12,6)
	_paint(pos,pos)
	assert(lab.walls.has_wall(pos) and lab.objects.get(pos+b-a)=="box" and lab.ground.at(pos)=="p")
	lab._history(false)
	assert(not lab.walls.has_wall(pos) and not lab.objects.has(pos+b-a))
	lab._history(true)
	lab._command("brush")
	lab.ui.choose("plate2")
	_paint(b,b,true)
	assert(not lab.objects.has(b))
	lab._history(false)
	assert(lab.objects.get(b)=="box")
	lab.ui.choose("w")
	lab._command("fill")
	_paint(a,a)
	assert(lab.ground.at(b)=="w" and lab.ground.at(pos)=="p")
	assert(lab.walls.has_wall(a) and lab.objects.get(b)=="box")
	lab._history(false)
	assert(lab.ground.at(b)=="p")
	lab._command("resize")
	await process_frame
	lab.dialog.cols.get_line_edit().text = "23"
	lab.dialog.rows.get_line_edit().text = "13"
	lab._command("apply_size")
	assert(lab.ground.dimensions()==Vector2i(23,13) and lab.spawn==Vector2i(3,2))
	assert(lab.walls.has_wall(a+Vector2i(2,1)) and lab.objects.has(b+Vector2i(2,1)))
	lab._history(false)
	assert(lab.ground.dimensions()==Vector2i(19,11) and lab.walls.has_wall(a))
	lab._command("resize")
	await process_frame
	lab.dialog.cols.get_line_edit().text = "9"
	lab._command("apply_size")
	assert(lab.dialog.visible and lab.dialog.crop_request==Rect2i())
	lab.dialog._align_at(0)
	lab._command("apply_size")
	assert(lab.dialog.visible and lab.dialog.crop_request.size.x==9)
	lab._command("apply_size")
	assert(not lab.dialog.visible and lab.ground.dimensions().x==9 and lab.objects.size()==1)
	assert(not lab.walls.has_wall(pos))
	lab._history(false)
	assert(lab.walls.has_wall(pos) and lab.objects.size()==2)
	assert(lab._flush())
	var original: String = store.encode(lab._snapshot())
	assert(original!="" and store.encode(store.load_slot(0))==original)
	lab._command("save")
	lab._command("slot3")
	lab._command("write")
	assert(not lab.dialog.visible and store.encode(store.load_slot(3))==original)
	lab._command("save")
	lab.dialog.field.text = "不同版本"
	lab._command("write")
	assert(lab.dialog.visible and store.encode(store.load_slot(3))==original)
	lab._command("close")
	lab._command("demo1")
	assert(lab.example==1)
	lab._command("import")
	lab.dialog.field.text = "not-a-map"
	lab._command("readcode")
	assert(lab.dialog.visible and lab.example==1)
	lab.dialog.field.text = original
	lab._command("readcode")
	assert(lab.editing and store.encode(lab._snapshot())==original)
	lab.queue_free()
	await process_frame
	await _launch()
	lab._command("library")
	lab._command("open3")
	assert(store.encode(lab._snapshot())==original)
	lab._command("open0")
	assert(store.encode(lab._snapshot())==original)
	lab.queue_free()
	await process_frame
	for slot in [0,3]:
		var file: String = store._path(slot)
		assert(file.get_base_dir()==folder)
		DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_EDITOR_OK")
	quit()
