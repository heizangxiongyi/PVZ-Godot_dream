extends "res://test/workshop_test_tree.gd"
## godot --headless --script res://test/workshop_elements_test.gd
const Rules := preload("res://scripts/plant_walk/workshop_rules.gd")
const R := Vector2i.RIGHT
const D := Vector2i.DOWN
const START := Vector2i(1, 3)
const NEAR := Vector2i(2, 3)
const FAR := Vector2i(3, 3)


func _initialize() -> void:
	_bushes()
	_blocked_box()
	_shots()
	_cross()
	_refresh()
	_thaw()
	_bridge()
	_plate_return()
	_lever_return()
	_radio_return()
	print("WORKSHOP_ELEMENTS_OK")
	quit()


func _board(objects: Dictionary, spawn := START) -> Dictionary:
	var rows := PackedStringArray()
	for y in 7:
		rows.append("g".repeat(11))
	return {"rows": rows, "walls": [], "spawn": spawn, "objects": objects}


func _bushes() -> void:
	var run := Rules.new()
	var dry := START - D
	var data := _board({NEAR: "bush", dry: "dry_bush", FAR: "goal"})
	run.setup(data)
	assert(run.burn_duration(NEAR) == 1.20 and run.burn_duration(dry) == 0.85)
	assert(run.burn_duration(FAR) == 0.0 and not run.ignite(FAR))
	assert(not run.ignite(Vector2i(-1, 0)) and not run.undo())
	assert(not run.move(R) and not run.move(-D) and not run.move(R + D))
	assert(run.ignite(NEAR) and run.burning[NEAR] == 0.0 and run.steps == 0)
	assert(not run.ignite(NEAR) and not run.advance_time(-1.0))
	assert(not run.advance_time(0.2) and run.ignite(dry))
	assert(not run.advance_time(0.84) and run.blocks_shot(dry) and not run.move(-D))
	assert(run.advance_time(0.01) and run.ashes.has(dry) and not run.burning.has(dry))
	assert(not run.ignite(dry) and not run.blocks_shot(dry) and run.can_step(-D))
	assert(run.blocks_shot(NEAR) and not run.can_step(R))
	assert(run.advance_time(0.15) and run.ashes.size() == 2 and run.burning.is_empty())
	assert(not run.advance_time(10.0) and run.move(R) and run.steps == 1)
	assert(run.undo() and run.ashes.size() == 2 and run.steps == 0)
	# 撤回第二次点火，第一丛退回点火前的燃烧进度。失败的点火不应留下记录。
	assert(run.undo() and run.ashes.is_empty() and run.burning.size() == 1)
	assert(is_equal_approx(run.burning[NEAR], 0.2) and run.blocks_shot(dry))
	assert(run.undo() and run.burning.is_empty() and not run.undo())
	assert(run.ignite(dry) and run.advance_time(0.85) and run.ignite(NEAR))
	run.setup(data)
	assert(not run.undo() and run.ashes.is_empty() and run.burning.is_empty())
	assert(run.blocks_shot(NEAR) and run.blocks_shot(dry))


func _blocked_box() -> void:
	var run := Rules.new()
	run.setup(_board({NEAR: "box", FAR: "dry_bush"}))
	assert(not run.move(R) and not run.ignite(NEAR) and run.ignite(FAR))
	for i in 50:
		assert(not run.advance_time(1.0 / 60.0))
	assert(not run.move(R) and run.advance_time(1.0 / 60.0))
	assert(run.move(R) and run.boxes.has(FAR) and run.blocks_shot(FAR))
	assert(run.undo() and run.boxes.has(NEAR) and not run.blocks_shot(FAR))
	assert(run.undo() and run.blocks_shot(FAR) and not run.move(R))


func _shots() -> void:
	var run := Rules.new()
	var data := _board({NEAR: "plate1", FAR: "gate1", FAR + R: "gate1", START - D: "box"})
	data.rows[4] = "gDggggggggg"
	data.walls = [NEAR + D]
	run.setup(data)
	assert(run.blocks_shot(Vector2i(-1, 0)) and run.blocks_shot(Vector2i(11, 1)))
	assert(run.blocks_shot(NEAR + D) and run.blocks_shot(START - D))
	assert(not run.blocks_shot(START) and not run.blocks_shot(NEAR))
	assert(not run.blocks_shot(START + D) and not run.can_step(D))
	assert(run.blocks_shot(FAR) and run.move(R) and not run.blocks_shot(FAR))
	assert(run.move(R) and not run.blocks_shot(FAR) and run.blocks_shot(FAR + R))
	assert(run.move(-R) and run.move(-R) and run.blocks_shot(FAR))


func _cross() -> void:
	var run := Rules.new()
	var data := _board({}, NEAR)
	data.rows[2] = "ggPDggggggg"
	data.rows[3] = "gDpDggggggg"
	data.rows[4] = "ggPgggggggg"
	data.walls = [NEAR + D]
	run.setup(data)
	run.freeze_cross()
	assert(run.ice.size() == 4)
	for pos: Vector2i in [NEAR, START, FAR, NEAR - D]:
		assert(run.ice[pos] == 3.0 and not run.blocks_shot(pos))
	assert(not run.ice.has(NEAR + D) and not run.ice.has(FAR - D))
	assert(run.can_step(R) and run.can_step(-R) and not run.can_step(R - D))
	assert(not run.advance_time(1.0))
	run.freeze_cross()
	assert(run.ice[NEAR] == 3.0 and run.ice[FAR] == 3.0)
	assert(run.advance_time(3.0) and run.ice.is_empty() and run.player == NEAR)
	assert(run.can_step(-D) and not run.can_step(R))
	assert(not run.undo())
	data.spawn = Vector2i.ZERO
	data.rows[0] = "PDggggggggg"
	run.setup(data)
	run.freeze_cross()
	assert(run.ice.size() == 2 and run.ice.has(Vector2i.ZERO) and run.ice.has(R))


func _refresh() -> void:
	# 冰豌豆离开再折返。十字范围内的旧冰都回满三秒，外侧格按各自的时间先化。
	var run := Rules.new()
	var data := _board({}, NEAR)
	data.rows[3] = "gPpDDgggggg"
	run.setup(data)
	run.freeze_cross()
	assert(not run.advance_time(0.7) and run.move(R))
	run.freeze_cross()
	assert(is_equal_approx(run.ice[START], 2.3))
	assert(run.ice[NEAR] == 3.0 and run.ice[FAR] == 3.0 and run.ice[FAR + R] == 3.0)
	assert(not run.advance_time(0.4) and run.move(-R))
	assert(is_equal_approx(run.ice[START], 1.9) and is_equal_approx(run.ice[FAR], 2.6))
	run.freeze_cross()
	for pos: Vector2i in [START, NEAR, FAR]:
		assert(run.ice[pos] == 3.0)
	assert(is_equal_approx(run.ice[FAR + R], 2.6))
	assert(run.advance_time(2.6) and not run.ice.has(FAR + R) and run.ice.size() == 3)
	assert(is_equal_approx(run.ice[FAR], 0.4) and run.can_step(R))
	assert(run.advance_time(0.4) and run.ice.is_empty() and not run.can_step(R))


func _thaw() -> void:
	var run := Rules.new()
	var bush := FAR - D
	var data := _board({bush: "bush"})
	data.rows[3] = "gggDDDggggg"
	run.setup(data)
	assert(run.move(R))
	run.freeze_cross()
	assert(not run.advance_time(0.5) and run.move(R))
	run.freeze_cross()
	assert(not run.advance_time(0.25) and run.move(R))
	run.freeze_cross()
	assert(run.player == FAR + R and run.steps == 3)
	assert(run.ignite(bush) and run.advance_time(5.0))
	assert(run.ice.is_empty() and run.player == NEAR and run.steps == 3 and run.ashes.has(bush))
	assert(run.undo() and run.player == FAR + R and run.steps == 3 and run.ice[FAR + R] == 3.0)
	assert(run.blocks_shot(bush) and run.burning.is_empty() and run.ashes.is_empty())
	assert(run.advance_time(3.0) and run.player == NEAR)
	assert(run.undo() and run.player == FAR and run.ice.size() == 2 and run.ice[FAR] == 2.75)
	assert(run.undo() and run.player == NEAR and run.ice.size() == 1 and run.ice[FAR] == 2.5)
	assert(run.undo() and run.player == START and run.ice.is_empty() and run.steps == 0)
	assert(run.move(R))
	run.freeze_cross()
	run.setup(data)
	assert(run.ice.is_empty() and run.player == START and not run.undo())


func _bridge() -> void:
	var run := Rules.new()
	var data := _board({NEAR: "box"}, FAR + D)
	data.rows[3] = "gggDDgggggg"
	run.setup(data)
	run.freeze_cross()
	assert(run.ice[FAR] == 3.0 and run.move(-R) and run.move(-R) and run.move(-D))
	assert(run.move(R) and run.bridges.get(FAR) == R and not run.ice.has(FAR))
	assert(run.move(R) and run.player == FAR)
	run.freeze_cross()
	assert(not run.ice.has(FAR) and run.ice[FAR + R] == 3.0)
	assert(run.move(R) and run.advance_time(3.0) and run.player == FAR)
	assert(run.undo() and run.undo() and run.undo() and run.player == START)
	assert(run.bridges.is_empty() and run.boxes.has(NEAR) and run.ice[FAR] == 3.0)


func _plate_return() -> void:
	var run := Rules.new()
	var count := NEAR - D
	var data := _board({NEAR: "plate1", FAR: "gate1", count: "count_g"})
	data.rows[3] = "ggggDgggggg"
	data.wires = {NEAR: 1, FAR: 1, count: 3}
	run.setup(data)
	assert(run.move(R) and run.move(R))
	assert(run.gate_open(FAR) and not run.gate_powered(FAR) and run.logic_at(count).value == 1)
	run.freeze_cross()
	assert(run.move(R) and not run.gate_open(FAR))
	# 刚离开的门已关，不应回到门内。退到上一块压板后立即通电并计入一次上升沿。
	assert(run.advance_time(3.0) and run.player == NEAR and run.steps == 3)
	assert(run.gate_powered(FAR) and run.logic_at(count).value == 2)
	assert(run.undo() and run.player == FAR and run.ice[FAR + R] == 3.0)
	assert(run.gate_open(FAR) and not run.gate_powered(FAR) and run.logic_at(count).value == 1)


func _lever_return() -> void:
	var run := Rules.new()
	var delay := NEAR - D
	var gate := FAR - D
	var data := _board({NEAR: "lever1", delay: "delay_g", gate: "gate2"})
	data.rows[3] = "gggDggggggg"
	data.wires = {NEAR: 1, delay: 3, gate: 2}
	run.setup(data)
	assert(run.move(R) and run.pressed(NEAR))
	run.freeze_cross()
	assert(run.move(R) and run.logic_at(delay).value == 1)
	assert(run.advance_time(3.0) and run.player == NEAR and run.pressed(NEAR))
	assert(run.logic_at(delay).value == 1 and not run.gate_open(gate))
	assert(run.move(-R) and run.gate_open(gate))
	assert(run.undo() and run.undo() and run.player == NEAR and run.pressed(NEAR))
	assert(run.logic_at(delay).value == 0 and run.ice[FAR] == 3.0)
	assert(run.undo() and not run.pressed(NEAR) and run.ice.is_empty())


func _radio_return() -> void:
	var run := Rules.new()
	var gate := Vector2i(8, 3)
	var data := _board({NEAR: "plate2", NEAR - D: "tx_07", gate - D: "rx_07", gate: "gate1"})
	data.rows[3] = "gggDggggggg"
	run.setup(data)
	assert(run.move(R) and run.gate_powered(gate))
	run.freeze_cross()
	assert(run.move(R) and not run.gate_powered(gate))
	assert(run.advance_time(3.0) and run.player == NEAR and run.gate_powered(gate))
