extends "res://test/workshop_test_tree.gd"
## 通过真实按钮编队、保存、重新打开，再逐个验证攻击和后台冷却。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
var lab
var isolated: Store
var released: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _settle(count := 3) -> void:
	for i in count:
		await process_frame


func _click(button: Button) -> void:
	assert(button.is_visible_in_tree())
	var center := button.get_global_rect().get_center()
	assert(root.get_visible_rect().has_point(center))
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = center
		root.push_input(e,true)
	await _settle()


func _new_lab() -> void:
	lab = load("res://scenes/plant_walk/workshop.tscn").instantiate()
	lab.store = isolated
	root.add_child(lab)
	current_scene = lab
	await _settle()
	lab._command("demo11")
	lab.cast.child_entered_tree.connect(_launched)
	await _settle()


func _launched(node: Node) -> void:
	if node.scene_file_path.begins_with("res://scenes/bullet/") or node.scene_file_path.ends_with("lawn_cattail_spike.tscn"):
		released.append(node.scene_file_path)


func _run() -> void:
	var base := OS.get_environment("TEMP") if OS.get_name()=="Windows" else "/tmp"
	var folder := base.path_join("garden_roster_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	isolated = Store.new(folder)
	await _new_lab()
	var right := InputEventMouseButton.new()
	right.position = lab.ground.get_global_transform_with_canvas()*Vector2(360,280)
	right.button_index = MOUSE_BUTTON_RIGHT
	for down in [true,false]:
		right.pressed = down
		root.push_input(right,true)
		await _settle()
		assert(lab.cast.held_aim == down and lab.cast.aim_preview.visible == down)
	await _click(lab.squad.strip.get_child(4))
	assert(lab.dialog.visible and lab.dialog.page=="party")
	await _click(lab.squad.heads[1])
	await _click(lab.squad.roster["pea"])
	assert(lab.squad.pending == ["ice","pea","fire","melon"])
	await _click(lab.squad.roster["cat"])
	await _click(lab.dialog.box.get_child(-1).get_child(1))
	assert(lab.party == ["pea","ice","fire","melon"] and lab.cast.active == "pea")
	for group in [["cat","lotus","fume","coconut"],["cob","cherry","leaf","torch"],["pea","ice","fire","melon"]]:
		await _click(lab.squad.strip.get_child(4))
		await _click(lab.squad.heads[0])
		for id: String in group:
			await _click(lab.squad.roster[id])
		await _click(lab.dialog.box.get_child(-1).get_child(2))
		assert(lab.party == group and not lab.dialog.visible)
		if group[0]=="cat":
			lab.queue_free()
			await _settle()
			await _new_lab()
			assert(lab.party == group and lab.cast.active == "cat")
		for i in 4:
			var id: String = group[i]
			await _click(lab.squad.slots[i])
			assert(lab.cast.active == id)
			for key: String in lab.cast.mounts:
				assert(lab.cast.mounts[key].visible == (key==id))
			var dest := Vector2(360,280)
			var count := released.size()
			if id not in ["cherry","leaf","torch"]:
				right.pressed = true
				root.push_input(right,true)
				await _settle()
				assert(lab.cast.aim_preview.visible)
				right.pressed = false
				root.push_input(right,true)
				assert(lab.cast.fire(dest))
				if id == "fire":
					for j in 22:
						if released.size() > count:
							break
						await _settle(1)
					assert(not lab.shots.shots.is_empty())
					lab._select_slot(3)
				await _settle(62)
				assert(released.size()==count+1, id+" 出手数量异常")
				if id == "fire":
					assert(lab.rules.ashes.has(Vector2i(4,3)))
				if id == "cob":
					assert(released.back().ends_with("bullet_016_cob_cannon.tscn"))
					assert(lab.cast.cooldown(id)>0)
			elif id == "cherry":
				assert(not lab.cast.fire(dest))
				for down in [true,false]:
					right.pressed = down
					root.push_input(right,true)
				await _settle(38)
				assert(lab.cast.cherry_pot.sprout.visible and lab.cast.cooldown(id)>0.0)
			elif id == "leaf":
				assert(not lab.cast.fire(dest))
				await _settle(5)
				assert(not lab.cast.actors.leaf.is_activate_umbrella)
			else:
				assert(not lab.cast.fire(dest))
				var left: float = lab.cast.cooldown("cherry")
				await _settle(12)
				assert(lab.cast.cooldown("cherry") < left)
			print("WS_CAST_OK ",id)
	assert(released.size()==9)
	# 固定帧测试会快于音频线程。结束前释放本次樱桃爆炸的音效。
	await _stop_test_sounds()
	await _settle()
	lab.queue_free()
	await _settle()
	for suffix in ["",".tmp",".bak"]:
		var path: String = folder.path_join(Store.PARTY_FILE)+suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(folder)
	print("WORKSHOP_ROSTER_OK")
	quit()
