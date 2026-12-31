extends "res://test/workshop_test_tree.gd"
# godot --headless --script res://test/workshop_logic_test.gd
const Rules := preload("res://scripts/plant_walk/workshop_rules.gd")
const R := Vector2i.RIGHT
const D := Vector2i.DOWN
const START := Vector2i(1, 2)
const SOURCE := Vector2i(2, 2)
const CHIP := Vector2i(4, 2)
const NEXT := Vector2i(7, 2)
const END := Vector2i(9, 2)


func _initialize() -> void:
	_combinational()
	_delay()
	_edges()
	_chain()
	_parallel()
	_faults()
	print("WORKSHOP_LOGIC_OK")
	quit()


func _board(kind: String, source := "lever1") -> Dictionary:
	return {
		"rows": PackedStringArray(["ggggggggggg", "ggggggggggg", "ggggggggggg", "ggggggggggg", "ggggggggggg"]),
		"walls": [], "spawn": START,
		"objects": {SOURCE: source, CHIP: kind, CHIP + R: "gate2"},
		"wires": {SOURCE: 1, SOURCE + R: 1, CHIP: 3, CHIP + R: 2},
	}


func _combinational() -> void:
	var run := Rules.new()
	for kind: String in ["and_g", "or_g", "not_g"]:
		var data := _board(kind)
		data.objects[SOURCE + R] = "plate1"
		run.setup(data)
		assert(run.logic_at(START).is_empty() and run.logic_at(SOURCE).is_empty())
		assert(run.distance_at(CHIP, 1) == 1 and run.distance_at(CHIP, 2) == 0)
		assert(run.distance_at(CHIP + R, 2) == 1)
		for n in 3:
			var info := run.logic_at(CHIP)
			assert(info.input == 1 and info.output == 2 and info.error.is_empty())
			assert(info.total == 2 and info.high == n)
			var expected := n == 2
			if kind == "or_g":
				expected = n > 0
			elif kind == "not_g":
				expected = n == 0
			assert(info.active == expected and info.value == int(expected))
			assert(run.live_at(CHIP, 1) == (n == 2))
			assert(run.live_at(CHIP, 2) == expected and run.gate_open(CHIP + R) == expected)
			info.active = not expected
			assert(run.logic_at(CHIP).active == expected)
			assert(run.move(R))
		assert(run.player == CHIP and run.logic_at(CHIP).high == 1)
		assert(run.undo() and run.logic_at(CHIP).high == 2)
		assert(run.undo() and run.logic_at(CHIP).high == 1)
		assert(run.undo() and run.logic_at(CHIP).high == 0)


func _delay() -> void:
	var run := Rules.new()
	var data := _board("delay_g")
	data.walls = [SOURCE - D]
	run.setup(data)
	assert(run.move(R) and run.logic_at(CHIP).value == 0)
	assert(not run.move(-D) and not run.move(Vector2i.ZERO) and run.steps == 1)
	assert(run.move(R) and run.logic_at(CHIP).value == 1 and not run.powered(2))
	assert(run.move(-R) and run.logic_at(CHIP).value == 0 and not run.powered(2))
	assert(run.undo() and run.logic_at(CHIP).value == 1)
	assert(run.move(R) and run.logic_at(CHIP).value == 2 and run.gate_open(CHIP + R))
	assert(run.undo() and run.logic_at(CHIP).value == 1 and not run.gate_open(CHIP + R))
	assert(run.move(R) and run.move(-R) and run.logic_at(CHIP).value == 2)
	assert(run.move(-R) and run.logic_at(CHIP).value == 0 and not run.powered(2))
	assert(run.undo() and run.logic_at(CHIP).value == 2 and run.powered(2))
	run.setup(data)
	assert(not run.undo() and run.logic_at(CHIP).value == 0 and not run.powered(2))


func _edges() -> void:
	var run := Rules.new()
	for kind: String in ["count_g", "latch_g"]:
		var data := _board(kind, "plate1")
		run.setup(data)
		for i in range(1, 6):
			var value := i % 4 if kind == "count_g" else i % 2
			var active := value == 3 if kind == "count_g" else value == 1
			assert(run.move(R) and run.logic_at(CHIP).value == value)
			assert(run.move(-R) and run.logic_at(CHIP).value == value)
			assert(run.logic_at(CHIP).high == 0 and run.gate_open(CHIP + R) == active)
			assert(run.undo() and run.logic_at(CHIP).value == value)
			assert(run.undo() and run.logic_at(CHIP).value == (i - 1) % (4 if kind == "count_g" else 2))
			assert(run.move(R) and run.move(-R) and run.powered(2) == active)
		run.setup(data)
		assert(run.logic_at(CHIP).value == 0 and not run.powered(2) and not run.undo())
	# 木箱持续压住踏板，经过多步也只有一次上升沿。
	var box := _board("count_g", "box")
	box.objects[SOURCE + R] = "plate1"
	run.setup(box)
	assert(run.move(R) and run.move(D) and run.move(R) and run.move(R))
	assert(run.logic_at(CHIP).value == 1 and run.logic_at(CHIP).high == 1)
	for i in 4:
		assert(run.undo())
	assert(run.logic_at(CHIP).value == 0 and run.boxes.has(SOURCE))


func _chain() -> void:
	var run := Rules.new()
	# 逆序摆放三段元件。初始非门为高，不能当作计数或翻转事件。
	for kind: String in ["and_b", "latch_b", "count_b", "delay_b"]:
		var data := _board("not_g")
		data.objects = {END + R: "gate2", END: "not_g", NEXT: kind, CHIP: "not_g", SOURCE: "lever1"}
		data.wires = {
			END + R: 2, END: 3, END - R: 1, NEXT: 3, NEXT - R: 2,
			CHIP + R: 2, CHIP: 3, CHIP - R: 1, SOURCE: 1,
		}
		run.setup(data)
		assert(run.logic_at(NEXT).input == 2 and run.logic_at(NEXT).output == 1)
		assert(run.logic_at(NEXT).high == 1 and run.logic_at(NEXT).total == 1)
		assert(run.logic_at(NEXT).value == int(kind == "and_b"))
		assert(run.gate_open(END + R) == (kind != "and_b"))
		if kind == "delay_b":
			assert(run.move(D) and run.logic_at(NEXT).value == 1)
			assert(run.move(-D) and run.logic_at(NEXT).value == 2 and not run.gate_open(END + R))
		assert(run.move(R) and not run.logic_at(CHIP).active and run.gate_open(END + R))
		assert(run.move(-R) and run.move(R))
		assert(run.logic_at(NEXT).value == (0 if kind == "delay_b" else 1))
		assert(run.gate_open(END + R) == (kind in ["count_b", "delay_b"]))
		assert(run.undo() and run.logic_at(NEXT).value == 0 and run.gate_open(END + R))


func _parallel() -> void:
	var run := Rules.new()
	# 蓝网有两个金转蓝元件和一个开关。普通门要求全亮，或门可以提前响应。
	var data := _board("and_g")
	data.objects[CHIP + D] = "or_g"
	data.objects[CHIP + R] = "lever2"
	data.objects[NEXT - R] = "gate2"
	data.objects[NEXT] = "or_b"
	data.objects[NEXT + R] = "gate1"
	data.wires.merge({CHIP + D: 3, NEXT - R: 2, NEXT: 3, NEXT + R: 1})
	run.setup(data)
	assert(run.logic_at(NEXT).total == 3 and run.logic_at(NEXT).high == 0)
	assert(run.move(R) and run.logic_at(NEXT).high == 2)
	assert(not run.gate_open(NEXT - R) and run.gate_open(NEXT + R))
	assert(run.move(R) and run.move(R) and run.move(R))
	assert(run.logic_at(NEXT).high == 3 and run.gate_open(NEXT - R))
	assert(run.undo() and run.logic_at(NEXT).high == 2 and not run.gate_open(NEXT - R))


func _faults() -> void:
	var run := Rules.new()
	var data := _board("not_g")
	data.objects[NEXT] = "not_b"
	data.objects[NEXT + R] = "gate1"
	data.wires.merge({NEXT - R: 2, NEXT: 3, NEXT + R: 1})
	for mask in [0, 1, 2, 3]:
		data.wires[CHIP] = mask
		if mask == 3:
			data.objects.erase(SOURCE)
		run.setup(data)
		for pos: Vector2i in [CHIP, NEXT]:
			assert(not run.logic_at(pos).error.is_empty() and not run.logic_at(pos).active)
		assert(not run.gate_open(CHIP + R) and not run.gate_open(NEXT + R))
		assert(run.distance_at(CHIP + R, 2) == (1 if mask == 3 else -1))
	# 双向反馈且另有真实高电平，环内普通门和下游非门都必须断开。
	data.objects[SOURCE] = "lever1"
	data.objects[SOURCE + R] = "gate1"
	data.objects[CHIP + D] = "and_b"
	data.wires[CHIP + D] = 3
	run.setup(data)
	assert(run.move(R) and run.pressed(SOURCE))
	for pos: Vector2i in [CHIP, CHIP + D, NEXT]:
		assert(not run.logic_at(pos).error.is_empty() and not run.logic_at(pos).active)
	assert(not run.gate_open(SOURCE + R) and not run.gate_open(CHIP + R) and not run.gate_open(NEXT + R))
	assert(not run.powered(1) and not run.powered(2))
	# 重开无导线旧图，缺线元件不能改变同色默认规则。
	data = _board("not_g")
	data.erase("wires")
	data.objects[SOURCE + R] = "gate1"
	run.setup(data)
	assert(not run.logic_at(CHIP).error.is_empty() and not run.powered(2))
	assert(run.move(R) and run.gate_open(SOURCE + R) and not run.gate_open(CHIP + R))
