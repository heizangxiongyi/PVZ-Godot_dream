extends "res://test/workshop_test_tree.gd"
## 从输入事件到重新开场，验证导线编辑、图纸和试玩共用同一张地图。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const Stamp := preload("res://scripts/plant_walk/workshop_stamp.gd")
const Layout := preload("res://scripts/plant_walk/workshop_layout.gd")
const CROSS := Vector2i(8,8)
const GOLD_GATE := Vector2i(12,6)
const BLUE_GATE := Vector2i(4,3)
var lab
var store
var folder: String


func _initialize() -> void:
	_run.call_deferred()


func _launch() -> void:
	store = Store.new(folder)
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	await process_frame


func _settle() -> void:
	# 等待编辑器在 _process 中重建规则，并让工具栏完成布局。
	await process_frame
	await process_frame


func _screen(at: Vector2i) -> Vector2:
	return lab.ground.get_global_transform_with_canvas() * (Vector2(at)*80+Vector2(40,40))


func _button(at: Vector2i, right: bool, down: bool, shift := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = _screen(at)
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event,true)


func _drag(points: Array, right := false) -> void:
	_button(points.front(),right,true)
	for i in range(1,points.size()):
		var motion := InputEventMouseMotion.new()
		motion.position = _screen(points[i])
		motion.relative = motion.position - _screen(points[i-1])
		motion.button_mask = MOUSE_BUTTON_MASK_RIGHT if right else MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
	_button(points.back(),right,false)


func _check_channels() -> void:
	var original: Dictionary = lab.wires.duplicate()
	assert(original[CROSS]==3 and lab.edit_rules.distance_at(GOLD_GATE,1)==10)
	var resized := Layout.resized(lab._snapshot(),Vector2i(19,13),Vector2i.ONE)
	for pos: Vector2i in original:
		assert(resized.wires[pos+Vector2i.ONE]==original[pos])
	var clipped := Layout.resized(resized,Vector2i(10,10),Vector2i.ZERO)
	assert(clipped.wires[CROSS+Vector2i.ONE]==3 and not clipped.wires.has(GOLD_GATE+Vector2i.ONE))
	assert(store.decode(store.encode(clipped)).wires==clipped.wires)
	assert(lab.edit_rules.distance_at(BLUE_GATE,2)>0)
	var event := InputEventKey.new()
	event.keycode = KEY_C
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
	assert(lab.ui.tool=="wire")
	lab._command("wire1")
	await _settle()
	_drag([Vector2i(7,8),Vector2i(9,8)],true)
	await _settle()
	assert(lab.past.size()==1 and lab.dirty and lab.example==-1)
	assert(lab.wires.get(CROSS)==2 and not lab.wires.has(Vector2i(7,8)) and not lab.wires.has(Vector2i(9,8)))
	assert(lab.edit_rules.distance_at(GOLD_GATE,1)==-1 and lab.edit_rules.distance_at(BLUE_GATE,2)>0)
	assert(lab.wire_check.cut==[GOLD_GATE] and lab.wire_check.missing.is_empty())
	var broken: Dictionary = lab.wires.duplicate()
	lab._history(false)
	assert(lab.wires==original and lab.past.is_empty() and lab.example==5 and not lab.dirty)
	lab._history(true)
	assert(lab.wires==broken and lab.dirty)
	lab._history(false)
	lab._command("wire")
	lab._command("wire2")
	_drag([Vector2i(8,9),Vector2i(8,7)],true)
	await _settle()
	assert(lab.wires.get(CROSS)==1 and lab.past.size()==1)
	assert(lab.edit_rules.distance_at(BLUE_GATE,2)==-1 and lab.edit_rules.distance_at(GOLD_GATE,1)==10)
	lab._history(false)
	assert(lab.wires==original)
	# 蓝线绕过了整条河。完整时不画捷径，断开一格时只补缺口。
	lab._command("autowire")
	await _settle()
	assert(lab.wires==original and lab.past.is_empty() and not lab.dirty)
	_drag([CROSS],true)
	assert(lab.wires[CROSS]==1)
	lab._command("autowire")
	await _settle()
	assert(lab.wires==original and lab.past.size()==2)
	lab._history(false)
	assert(lab.wires[CROSS]==1)
	lab._history(false)
	assert(lab.wires==original and lab.past.is_empty())
	# Shift 预览时不能直接修改地图，落笔后整条线一步撤回。
	var start := Vector2i(14,8)
	var end := Vector2i(16,4)
	_button(start,false,true,true)
	assert(lab.drag_tool=="wire" and lab.wires==original)
	_button(end,false,false,true)
	await _settle()
	assert(lab.wires.size()==original.size()+7 and lab.past.size()==1)
	for x in range(14,17):
		assert(lab.wires[Vector2i(x,8)]==2)
	for y in range(4,9):
		assert(lab.wires[Vector2i(16,y)]==2)
	lab._history(false)
	assert(lab.wires==original)
	# 清掉这一色后恢复同号联动。一键接回全部端点不能动另一色。
	lab._command("wire1")
	lab._command("unwire")
	await _settle()
	var blue := {}
	for at: Vector2i in original:
		if original[at] & 2:
			blue[at] = 2
	assert(lab.wires==blue and not lab.edit_rules.wired(1) and lab.edit_rules.wired(2))
	lab._command("autowire")
	await _settle()
	assert(lab.past.size()==2 and lab.edit_rules.distance_at(GOLD_GATE,1)>0)
	for at: Vector2i in lab.wires:
		assert((lab.wires[at] & 2)==blue.get(at,0))
	for at: Vector2i in blue:
		assert((lab.wires.get(at,0) & 2)!=0)
	lab._history(false)
	assert(lab.wires==blue)
	lab._history(false)
	assert(lab.wires==original and lab.example==5 and lab.past.is_empty())


func _draw_and_save() -> Array:
	lab._command("wire")
	lab._command("wire1")
	await _settle()
	# 单次斜向快拖穿过墙、深水和出生点，最后穿过箱子接到金色压板。
	var wall := Vector2i(5,3)
	var water := Vector2i(2,6)
	var stroke := [wall,water,Vector2i(2,8),Vector2i(4,8)]
	_drag(stroke)
	await _settle()
	assert(lab.past.size()==1 and lab.edit_rules.distance_at(wall,1)==10)
	assert(lab.walls.has_wall(wall) and lab.wires.get(wall)==1)
	assert(lab.ground.at(water)=="D" and lab.wires.get(water)==3)
	assert(lab.spawn==Vector2i(2,8) and lab.wires.get(lab.spawn)==3)
	assert(lab.objects.get(Vector2i(3,8))=="box" and lab.wires.get(Vector2i(3,8))==1)
	_drag(stroke)
	assert(lab.past.size()==1)
	var code: String = store.encode(lab._snapshot())
	assert(code.begins_with("GARDEN2."))
	lab._history(false)
	assert(lab.past.is_empty() and not lab.wires.has(wall) and lab.wires[water]==2)
	lab._history(true)
	assert(store.encode(lab._snapshot())==code)
	lab._command("select")
	_drag([Vector2i(4,8),Vector2i(1,6)])
	assert(lab.ui.tool=="paste" and lab.copied.size==Vector2i(4,3))
	lab._command("rotate")
	assert(lab.copied.size==Vector2i(3,4))
	var cells: Array = lab.copied.cells.duplicate(true)
	assert(cells[0].size()==4)
	assert(cells[5]==[Vector2i(2,1),"D",false,"",3])
	assert(cells[6]==[Vector2i(0,2),"k",false,"box",1])
	assert(cells[9]==[Vector2i(0,3),"k",false,"plate1",1])
	assert(cells[11][2] and cells[11].size()==4)
	lab._command("file_plan")
	lab.dialog.field.text = "双线过水"
	lab._command("write_plan1")
	assert(not lab.dialog.visible and lab.shelf.load_slot(1).cells==cells)
	assert(lab._flush() and store.encode(store.load_slot(0))==code)
	lab._command("save")
	lab._command("slot3")
	lab._command("write")
	assert(not lab.dialog.visible and store.encode(store.load_slot(3))==code)
	return cells


func _reopen(code: String, cells: Array) -> void:
	lab.queue_free()
	await process_frame
	await _launch()
	for slot in [0,3]:
		lab._command("library")
		lab._command("open"+str(slot))
		assert(lab.editing and store.encode(lab._snapshot())==code)
	lab._command("plans")
	lab._command("use_plan1")
	assert(lab.ui.tool=="paste" and lab.copied.cells==cells)
	for i in 3:
		lab._command("paste_layer")
	assert(lab.paste_layer==Stamp.Layer.WIRES)
	await _settle()
	# 只铺导线。原来的蓝色开关、深水和墙均保留，叠加金线构成交叉。
	var at := Vector2i(8,2)
	var before: Dictionary = lab.wires.duplicate()
	_drag([at])
	assert(lab.past.size()==1 and lab.objects.get(Vector2i(8,4))=="lever2")
	assert(lab.walls.has_wall(Vector2i(10,3)) and lab.wires[Vector2i(10,3)]==3)
	assert(lab.ground.at(Vector2i(8,5))=="D" and lab.wires[Vector2i(8,5)]==3)
	assert(lab.wires[Vector2i(8,4)]==3 and lab.wires!=before)
	_drag([at])
	assert(lab.past.size()==1)
	lab._history(false)
	assert(store.encode(lab._snapshot())==code)
	lab._change_mode()
	assert(not lab.editing and lab.rules.distance_at(Vector2i(5,3),1)==10)
	lab._step(Vector2i.RIGHT)
	assert(lab.rules.gate_open(GOLD_GATE) and not lab.rules.gate_open(BLUE_GATE))
	assert(lab.rules.live_at(CROSS,1) and not lab.rules.live_at(CROSS,2))
	assert(store.encode(lab._snapshot())==code)
	assert(lab._flush())


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name()=="Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_wires_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	await _launch()
	lab._command("demo5")
	assert(lab.example==5 and not lab.editing)
	lab._change_mode()
	await _settle()
	await _check_channels()
	var cells: Array = await _draw_and_save()
	var code: String = store.encode(lab._snapshot())
	await _reopen(code,cells)
	var plan_path: String = lab.shelf._path(1)
	lab.queue_free()
	await process_frame
	assert(plan_path.get_base_dir()==store.blueprint_directory())
	for path: String in [store._path(0),store._path(3),plan_path]:
		assert(path.get_base_dir() in [folder,store.blueprint_directory()])
		for suffix in ["",".tmp",".bak"]:
			if FileAccess.file_exists(path+suffix):
				DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(store.blueprint_directory())
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_WIRE_EDITOR_OK")
	quit()
