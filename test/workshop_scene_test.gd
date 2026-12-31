extends "res://test/workshop_test_tree.gd"
## godot --headless --fixed-fps 30 --quit-after 4350 --script res://test/workshop_scene_test.gd
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const Levels := preload("res://scripts/plant_walk/workshop_levels.gd")
const Solutions := preload("res://test/workshop_rules_test.gd")

var lab


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 入树前替换存档目录，确保打开地图册和退出场景都不会读写玩家作品。
	var temp := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(temp.is_absolute_path())
	var folder := temp.path_join("workshop_scene_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(folder))
	var isolated := Store.new(folder)
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = isolated
	root.add_child(lab)
	current_scene = lab
	await process_frame
	assert(lab.store == isolated)
	assert(not lab.editing and lab.ui != null and lab.props != null)
	var levels := Levels.all_maps()
	var first_code := isolated.encode(lab._snapshot())
	assert(first_code != "" and first_code == isolated.encode(levels[0]))
	lab._command("library")
	await process_frame
	assert(lab.dialog.visible and lab.dialog.page == "library")
	lab._command("close")
	await process_frame
	assert(not lab.dialog.visible)
	# 第一关第一步把箱子推到压力板上，门、箱子精灵和规则同时更新。
	var start: Vector2i = levels[0].spawn
	var box := start + Vector2i.UP
	var plate := box + Vector2i.UP
	var gate := Vector2i(6,3)
	for action in ["backstep","retry","edit"]:
		lab._step(Vector2i.UP)
		assert(lab.walk != null and lab.walk.is_running())
		await lab.walk.finished
		await process_frame
		assert(lab.cell == box and lab.rules.boxes.has(plate))
		assert(lab.rules.gate_open(gate) and lab.props._fixtures[gate].get_meta("active"))
		assert(lab.props._boxes.has(plate) and not lab.props._boxes.has(box))
		assert(isolated.encode(lab._snapshot()) == first_code)
		if action == "edit":
			lab._change_mode()
			await process_frame
			assert(lab.editing and lab.props._boxes.has(box))
			assert(lab.objects[box] == "box" and lab.objects[plate] == "plate1")
			assert(not lab.props._fixtures[gate].get_meta("active"))
			assert(isolated.encode(lab._snapshot()) == first_code)
			lab._change_mode()
		else:
			lab._command(action)
		await process_frame
		assert(not lab.editing and lab.cell == start and lab.rules.steps == 0)
		assert(not lab.rules.gate_open(gate) and lab.rules.boxes.has(box))
		assert(lab.props._boxes.has(box) and not lab.props._fixtures[gate].get_meta("active"))
	print("WORKSHOP_SCENE_RESET_OK")
	for i in levels.size():
		var data := levels[i]
		var source := isolated.encode(data)
		assert(not source.is_empty() and isolated.encode(lab._snapshot()) == source)
		assert(lab.cell == data.spawn and lab.rules.steps == 0)
		var route: String = Solutions.ROUTES[i].replace(" ", "")
		for j in route.length():
			if i == 11:
				if j in [0,8]:
					var shrub := Vector2i(4 if j==0 else 10,3)
					lab._select_slot(2)
					await process_frame
					assert(lab.cast.fire(Vector2(shrub*80)+Vector2(40,40)))
					await create_timer(2.4).timeout
					assert(lab.rules.ashes.has(shrub))
				if j == 4:
					lab._select_slot(1)
			var dir: Vector2i = Solutions.DIR[route[j]]
			var next: Vector2i = lab.cell + dir
			assert(lab.rules.can_step(dir), "%s 第 %d 步无法移动" % [data.name,j+1])
			lab._step(dir)
			assert(lab.walk != null and lab.walk.is_running())
			await lab.walk.finished
			await process_frame
			assert(lab.cell == next and lab.rules.player == next and lab.rules.steps == j+1)
			assert(lab.pot.position.is_equal_approx(lab._foot()))
			assert(lab.props._boxes.size() == lab.rules.boxes.size())
			for pos: Vector2i in lab.rules.boxes:
				assert(lab.props._boxes.has(pos))
		assert(lab.rules.won and lab.dialog.visible and lab.dialog.page == "won")
		assert(isolated.encode(lab._snapshot()) == source)
		print("WORKSHOP_SCENE_LEVEL_OK ",i+1," ",lab.rules.steps)
		if i+1 < levels.size():
			lab._command("next")
			await process_frame
			assert(not lab.dialog.visible and not lab.editing)
	lab._command("retry")
	await process_frame
	assert(not lab.dialog.visible and not lab.rules.won and lab.rules.steps == 0)
	assert(lab.cell == levels.back().spawn)
	await _stop_test_sounds()
	lab.queue_free()
	await process_frame
	for slot in 7:
		for ext in ["",".bak",".tmp"]:
			var path: String = isolated._path(slot) + ext
			assert(path.get_base_dir() == folder)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	print("WORKSHOP_SCENE_OK")
	quit()
