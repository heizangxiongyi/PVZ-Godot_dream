extends "res://test/workshop_test_tree.gd"
## 真实点击工坊界面，验证从样板、分层放置到重新开场后的图纸复用。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const Stamp := preload("res://scripts/plant_walk/workshop_stamp.gd")
var lab
var store
var folder: String


func _initialize() -> void:
	_run.call_deferred()


func _launch() -> void:
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = store
	root.add_child(lab)
	current_scene = lab
	lab._change_mode()
	await process_frame
	await process_frame


func _click(title: String) -> void:
	await process_frame
	await process_frame
	var found := false
	for button: Button in lab.ui.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and not button.disabled and (button.text == title or button.tooltip_text == title):
			var at := button.get_global_rect().get_center()
			for down in [true,false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.position = at
				event.pressed = down
				root.push_input(event,true)
			found = true
			break
	assert(found,title)
	await process_frame


func _run() -> void:
	var temp := OS.get_environment("TEMP") if OS.get_name()=="Windows" else "/tmp"
	assert(temp.is_absolute_path())
	folder = temp.path_join("garden_plans_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	store = Store.new(folder)
	await _launch()
	var before: String = store.encode(lab._snapshot())
	await _click("图纸库")
	assert(lab.dialog.page=="plans")
	await _click("花园门廊")
	assert(lab.ui.tool=="paste" and lab.copied.size==Vector2i(5,4))
	await _click("右转 R")
	assert(lab.copied.size==Vector2i(4,5))
	await _click("左右镜像 H")
	var plan: Array = lab.copied.cells.duplicate(true)
	await _click("存为图纸")
	lab.dialog.field.text = "旋转门廊"
	await _click("01   空图纸")
	assert(not lab.dialog.visible and lab.shelf.load_slot(1).cells==plan)
	await _click("存为图纸")
	lab.dialog.field.text = "确认测试"
	await _click("01   旋转门廊")
	assert(lab.dialog.visible and lab.shelf.load_slot(1).name=="旋转门廊")
	await _click("关闭  Esc")
	await _click("还原")
	assert(lab.copied.size==Vector2i(5,4))
	assert(not lab.dirty and store.encode(lab._snapshot())==before)
	# 只铺地面时原有墙和机关保持不变。
	await _click("整块覆盖")
	assert(lab.paste_layer==Stamp.Layer.GROUND)
	var objects: Dictionary = lab.objects.duplicate()
	var walls: Array = lab.walls.blocks.keys()
	lab._paste(Vector2i(2,3))
	assert(lab.objects==objects and lab.walls.blocks.keys()==walls)
	assert(lab.ground.at(Vector2i(2,3))=="f")
	lab._history(false)
	assert(store.encode(lab._snapshot())==before)
	assert(lab.example==0 and not lab.dirty)
	lab._history(true)
	assert(lab.example==-1 and lab.dirty)
	lab._history(false)
	assert(lab.example==0 and not lab.dirty)
	# 叠加建筑时保留原有地形和空白处物件。
	lab._command("paste")
	await _click("只铺地面")
	assert(lab.paste_layer==Stamp.Layer.BUILDINGS)
	var rows: PackedStringArray = lab.ground.rows.duplicate()
	lab._paste(Vector2i(1,3))
	assert(lab.ground.rows==rows)
	assert(lab.objects.get(Vector2i(3,4))=="gate1" and lab.objects.get(Vector2i(2,5))=="lever1")
	assert(lab.objects.get(Vector2i(3,5))=="plate1" and lab.objects.get(Vector2i(3,6))=="box")
	assert(lab.past.size()==1)
	lab._history(false)
	assert(store.encode(lab._snapshot())==before)
	assert(lab._flush())
	lab.queue_free()
	await process_frame
	await _launch()
	lab._command("demo2")
	lab._change_mode()
	await _click("图纸库")
	await _click("01   旋转门廊")
	assert(lab.copied.cells==plan and lab.paste_layer==Stamp.Layer.ALL)
	assert(not lab.dirty and lab.past.is_empty())
	lab._paste(Vector2i(0,0))
	assert(not store.encode(lab._snapshot()).is_empty())
	assert(lab.past.size()==1 and lab.spawn==Vector2i(5,8))
	lab._command("brush")
	lab._change_mode()
	assert(not lab.editing and lab.rules.steps==0)
	assert(lab._flush())
	lab.queue_free()
	await process_frame
	for path: String in [store._path(0),store.blueprint_directory().path_join("blueprint_1.txt")]:
		for suffix in ["",".tmp",".bak"]:
			if FileAccess.file_exists(path+suffix):
				DirAccess.remove_absolute(path+suffix)
	DirAccess.remove_absolute(store.blueprint_directory())
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_PLANS_UI_OK")
	quit()
