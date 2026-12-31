extends "res://test/workshop_test_tree.gd"
## 单独加载两关，比较同一次左键长按的出手帧、弹速、缩放和方向。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")

var ticks := 0
var times := []
var bodies := []
const LEVELS := ["res://scenes/plant_walk/lawn_walk.tscn","res://scenes/plant_walk/workshop.tscn"]


func _initialize() -> void:
	run.call_deferred()


func collect(item: Node):
	if item.scene_file_path.ends_with("bullet_001_pea.tscn"):
		times.append(ticks)
		bodies.append([item.speed, item.scale, item.direction])


func button(down: bool):
	var point := Vector2(117,160)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = root.get_final_transform()*point
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func run():
	var temp := OS.get_environment("TEMP") if OS.get_name()=="Windows" else "/tmp"
	var folder := temp.path_join("garden_parity_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	assert(temp.is_absolute_path() and not DirAccess.dir_exists_absolute(folder))
	# 无窗口运行时虚拟窗口只有 64×64，避免黑边使鼠标落在视口外，影响连发。
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var first := []
	for idx in 2:
		var game = load(LEVELS[idx]).instantiate()
		if idx == 1:
			game.store = Store.new(folder)
		root.add_child(game)
		current_scene = game
		for i in 8:
			await process_frame
		assert(save_timer_stopped)
		var actor = game if idx == 0 else game.cast
		if idx == 0:
			actor._set_selected_actor(actor.player)
		else:
			game._select_slot(0)
		assert(actor.selected_actor == actor.player)
		actor.child_entered_tree.connect(collect)
		times = []
		bodies = []
		ticks = 0
		button(true)
		assert(actor._attack_held)
		for i in 100:
			ticks += 1
			await process_frame
		button(false)
		for i in 20:
			ticks += 1
			await process_frame
		print("WS_PARITY_FRAMES ",idx," ",times)
		assert(times.size() >= 3)
		if idx == 0:
			first = [times,bodies]
		else:
			assert([times,bodies] == first)
		await _stop_test_sounds()
		game.queue_free()
		for j in 7:
			await process_frame
	if DirAccess.dir_exists_absolute(folder):
		DirAccess.remove_absolute(folder)
	print("WORKSHOP_PARITY_OK")
	quit()
