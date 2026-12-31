extends "res://test/workshop_test_tree.gd"
# godot --headless --script res://test/workshop_rules_test.gd
const Rules := preload("res://scripts/plant_walk/workshop_rules.gd")
const Levels := preload("res://scripts/plant_walk/workshop_levels.gd")
const R := Vector2i.RIGHT
const D := Vector2i.DOWN
const START := Vector2i(1, 1)
const DIR := {"L": Vector2i.LEFT, "R": R, "U": Vector2i.UP, "D": D}
const ROUTES := [
	"U RRR UUUUU",
	"RR DD RRRRRRRR U LL D L U LL UUUUU",
	"LLL RR UUUU RRRRRRR DDDD RR U LL UUU RR UUU",
	"RRRRRR UU",
	"R L U LLL D RRRRRRRRRR UU R UUU",
	"R U RRRRRRRRR UUU LLLLLLLL UUU",
	"RRRRRRRRRRRR",
	"RRRRRRRR R L RRRR",
	"RR LR LR RRRRRRRRRRR",
	"R D RR U RRRRRRRR",
	"RRRRRRRR UUU RRRRRR",
	"RRRR RRRR RRR",
]


func _initialize() -> void:
	_examples()
	_circuits()
	_collision()
	_free_play()
	_water()
	_bridges()
	_crossing()
	_branches()
	_wired_inputs()
	print("WORKSHOP_RULES_DONE")
	quit()


func _examples() -> void:
	var maps := Levels.all_maps()
	assert(maps.size() == ROUTES.size())
	for i in maps.size():
		var data := maps[i]
		var size := Vector2i(data.rows[0].length(), data.rows.size())
		for row: String in data.rows:
			assert(row.length() == size.x)
		var used := {}
		for pos: Vector2i in [data.spawn] + Array(data.walls) + data.objects.keys():
			assert(Rect2i(Vector2i.ZERO, size).has_point(pos) and not used.has(pos))
			assert(data.rows[pos.y][pos.x] != "D")
			used[pos] = true
		var run := Rules.new()
		run.setup(data)
		var boxes := run.boxes.duplicate()
		var initial_power := [run.powered(1),run.powered(2)]
		for pos: Vector2i in data.objects:
			var radio := run.radio_at(pos)
			if not radio.is_empty():
				assert(radio.error.is_empty(),data.name+" "+radio.error)
			var part := run.logic_at(pos)
			if not part.is_empty():
				assert(part.error.is_empty(),data.name+" "+part.error)
		var route: String = ROUTES[i].replace(" ", "")
		for j in route.length():
			var direction: Vector2i = DIR[route[j]]
			if i == 11:
				if j in [0,8]:
					var obstacle := Vector2i(4 if j==0 else 10,3)
					assert(run.ignite(obstacle))
					assert(run.advance_time(1.25))
				if j in [4,5,6,7]:
					run.freeze_cross()
				run.advance_time(0.425)
			assert(not run.won and run.can_step(direction), "%s 走不通，第 %d 步" % [data.name, j + 1])
			assert(run.move(direction))
		assert(run.won and run.steps == route.length())
		assert(run.bridges.size() == {3:1,4:2}.get(i,0))
		assert(not run.move(R))
		while run.undo():
			assert(not run.won)
		assert(run.steps == 0 and run.player == data.spawn and run.boxes == boxes)
		assert(run.bridges.is_empty())
		assert(initial_power == [run.powered(1),run.powered(2)])
		assert(data == Levels.all_maps()[i])


func _board(contents: Dictionary) -> Dictionary:
	return {"spawn": START, "walls": [], "objects": contents,
			"rows": PackedStringArray(["gggggg", "gggggg", "gggggg", "gggggg"])}


func _circuits() -> void:
	var run := Rules.new()
	var switch := START + R
	var door := START + 2 * R
	run.setup(_board({switch: "lever1", door: "gate1", door + D: "gate2"}))
	assert(not run.powered(1) and not run.powered(2))
	assert(run.move(R) and run.pressed(switch) and run.gate_open(door))
	assert(not run.gate_open(door + D) and not run.gate_open(switch))
	assert(run.move(-R) and run.pressed(switch))
	assert(run.move(R) and not run.pressed(switch) and not run.can_step(R))
	assert(run.undo() and run.pressed(switch))
	run.setup(_board({switch: "plate1", door: "gate1", door + D: "gate1"}))
	assert(run.move(R) and run.gate_open(door + D))
	assert(run.move(R) and not run.powered(1))
	assert(run.gate_open(door) and not run.gate_open(door + D))
	assert(run.move(R) and not run.gate_open(door))
	assert(run.undo() and run.gate_open(door))
	var box_door := door + R
	run.setup(_board({switch: "plate1", door: "box", box_door: "gate1", box_door + R: "gate1"}))
	assert(run.move(R) and run.move(R))
	assert(run.boxes.has(box_door) and run.gate_open(box_door) and not run.powered(1))
	assert(not run.move(R) and run.steps == 2)
	assert(run.undo() and run.boxes.has(door) and run.powered(1))


func _collision() -> void:
	var run := Rules.new()
	run.setup(_board({START + R: "box", START + 2 * R: "box"}))
	assert(not run.move(R) and not run.move(R + D) and not run.move(R - D))
	assert(not run.move(Vector2i.ZERO) and not run.move(R * 2))
	assert(not run.undo() and run.steps == 0)
	run.setup(_board({START + R + D: "box"}))
	assert(not run.move(R + D))
	var walled := _board({})
	walled.walls.append(START + D)
	run.setup(walled)
	assert(not run.move(D) and not run.move(R + D) and not run.move(D - R))
	assert(run.move(-R) and not run.move(-R))


func _free_play() -> void:
	var run := Rules.new()
	run.setup(_board({}))
	assert(run.move(R + D) and run.move(-R - D) and not run.won)
	run.setup(_board({START + R: "goal", START + D: "goal"}))
	assert(run.move(R) and run.won and run.undo())
	assert(run.move(D) and run.won)


func _water() -> void:
	var run := Rules.new()
	var data := _board({})
	data.rows[1] = "ggDggg"
	run.setup(data)
	assert(run.is_deep(START + R) and not run.is_deep(Vector2i(-1, 0)))
	assert(not run.is_deep(Vector2i(1, 4)) and not run.is_deep(START))
	assert(not run.move(R) and not run.move(R + D) and not run.move(R - D))
	assert(run.move(D) and not run.move(R - D))
	data.rows[1] = "ggpPgg"
	run.setup(data)
	assert(run.move(R) and run.move(R) and run.bridges.is_empty())
	data.objects[START + R] = "box"
	run.setup(data)
	assert(run.move(R) and run.boxes.has(START + 2 * R) and run.bridges.is_empty())
	# 纵向落水也保留铺桥方向。斜推不应消耗木箱。
	data.rows[1] = "gggggg"
	data.rows[3] = "gDgggg"
	data.objects = {START + D: "box"}
	run.setup(data)
	assert(not run.move(R + D) and run.steps == 0 and run.bridges.is_empty())
	assert(run.move(D) and run.bridges.get(START + 2 * D) == D)
	assert(run.move(D) and run.is_deep(run.player) and not run.move(D))
	assert(run.undo() and run.undo() and run.bridges.is_empty() and run.boxes.has(START + D))


func _bridges() -> void:
	var run := Rules.new()
	var sluice := Levels.all_maps()[4]
	var a := Vector2i(7, 6)
	var b := a + R
	var gate := Vector2i(13, 3)
	run.setup(sluice)
	assert(run.move(R) and run.bridges == {a: R})
	assert(run.move(R) and run.player == a and not run.move(R))
	assert(not run.move(R + D) and not run.move(R - D))
	assert(run.undo() and run.undo() and run.bridges.is_empty() and run.boxes.has(a - R))
	# 拉下开关，再把第二只箱子推上第一节桥。已有桥面不应吞箱。
	for key in "RLULLLDRRRR":
		assert(run.move(DIR[key]))
	assert(run.pressed(Vector2i(2, 5)) and not run.gate_open(gate))
	assert(run.bridges == {a: R} and run.boxes.has(a))
	assert(run.undo() and run.bridges == {a: R} and run.boxes.has(a - R))
	assert(run.move(R) and run.move(R) and run.player == a)
	assert(run.bridges == {a: R, b: R} and not run.boxes.has(b))
	assert(run.undo() and run.bridges == {a: R} and run.boxes.has(a))
	assert(run.move(R) and run.move(R) and run.player == b)
	for i in 4:
		assert(run.move(R))
	assert(run.pressed(Vector2i(13, 6)) and run.powered(2) and run.gate_open(gate))
	assert(run.undo() and not run.gate_open(gate) and run.bridges.size() == 2)
	run.setup(sluice)
	assert(run.bridges.is_empty() and run.boxes.size() == 3 and not run.undo())
	assert(not run.pressed(Vector2i(2, 5)) and run.is_deep(a) and run.is_deep(b))


func _crossing() -> void:
	var run := Rules.new()
	var data := Levels.all_maps()[5]
	var cross := Vector2i(8, 8)
	var gold := Vector2i(12, 6)
	var blue := Vector2i(4, 3)
	run.setup(data)
	assert(run.wired(1) and run.wired(2))
	assert(run.network_at(cross, 1) >= 0 and run.network_at(cross, 2) >= 0)
	assert(run.network_at(cross, 1) != run.network_at(cross, 2))
	assert(run.network_at(cross, 1) == run.network_at(gold, 1))
	assert(run.network_at(cross, 2) == run.network_at(blue, 2))
	assert(run.network_at(gold, 2) == -1 and run.distance_at(gold, 2) == -1)
	assert(run.distance_at(cross, 1) == 4 and run.distance_at(cross, 2) == 4)
	assert(run.distance_at(gold, 1) == 10 and run.distance_at(blue, 2) == 19)
	assert(not run.live_at(cross, 1) and not run.live_at(cross, 2))
	assert(run.move(R) and run.live_at(cross, 1) and not run.live_at(cross, 2))
	assert(run.gate_open(gold) and not run.gate_open(blue))
	for key in "URRRRRRRRRUUULLLL":
		assert(run.move(DIR[key]))
	assert(run.live_at(cross, 1) and run.live_at(cross, 2) and run.gate_open(blue))
	assert(run.undo() and not run.live_at(cross, 2) and run.live_at(cross, 1))
	# 掐断金门前的导线，踏板所在分支仍通电，另一端没有输入。
	data.wires.erase(Vector2i(12, 7))
	run.setup(data)
	assert(run.move(R) and run.powered(1) and not run.gate_open(gold))
	assert(run.distance_at(gold, 1) == -1 and run.distance_at(cross, 1) == 4)


func _branches() -> void:
	var run := Rules.new()
	var a := Vector2i(2, 1)
	var b := Vector2i(2, 3)
	var island := Vector2i(4, 2)
	var unplugged := Vector2i(5, 1)
	var auto_gate := Vector2i(0, 2)
	var data := _board({
		a: "lever1", a + R: "gate1", b: "lever1", b + R: "gate1",
		island: "gate1", unplugged: "gate1", Vector2i(5, 0): "plate1",
		START + D: "lever2", auto_gate: "gate2",
	})
	data.wires = {a: 1, a + R: 1, b: 1, b + R: 1, island: 1}
	run.setup(data)
	assert(run.wired(1) and not run.wired(2))
	assert(run.network_at(a, 1) != run.network_at(b, 1))
	assert(run.network_at(island, 1) >= 0 and run.distance_at(island, 1) == -1)
	assert(run.network_at(unplugged, 1) == -1)
	assert(run.move(R) and run.gate_open(a + R) and not run.gate_open(b + R))
	assert(run.powered(1) and not run.gate_open(island) and not run.gate_open(unplugged))
	assert(run.move(-R) and run.move(D) and run.gate_open(auto_gate))
	assert(run.powered(2) and not run.live_at(auto_gate, 2))
	assert(run.move(D) and run.move(R) and run.gate_open(a + R) and run.gate_open(b + R))
	assert(run.undo() and not run.gate_open(b + R) and run.powered(1))
	# 重载无导线的旧地图，恢复全图同组联动，不能沿用上次的分支或电力。
	data.erase("wires")
	run.setup(data)
	assert(not run.wired(1) and not run.wired(2) and not run.powered(2))
	assert(run.network_at(a, 1) == -1 and run.distance_at(a, 1) == -1)
	assert(run.move(R) and not run.gate_open(a + R))


func _wired_inputs() -> void:
	var run := Rules.new()
	var a := START + R
	var b := a + 2 * R
	var data := _board({a: "lever1", b: "plate1", b + R: "gate1"})
	data.wires = {a: 1, a + R: 1, b: 1, b + R: 1}
	run.setup(data)
	assert(run.distance_at(a, 1) == 0 and run.distance_at(b, 1) == 0)
	assert(run.distance_at(b + R, 1) == 1)
	assert(run.move(R) and run.move(R) and not run.powered(1))
	assert(run.move(R) and run.gate_open(b + R))
	assert(run.move(R) and not run.live_at(b + R, 1) and run.gate_open(b + R))
	assert(run.undo() and run.live_at(b + R, 1))
	assert(run.undo() and not run.gate_open(b + R))
	# 导线可以穿墙和深水。只有同色输入能为该格导线供电。
	data = _board({a: "lever1", b + R: "gate1"})
	data.rows[1] = "ggggDg"
	data.walls = [a + R]
	data.wires = {a: 3, a + R: 1, b: 1, b + R: 1}
	run.setup(data)
	assert(run.move(R) and run.gate_open(b + R) and run.distance_at(b + R, 1) == 3)
	assert(not run.live_at(a, 2) and run.distance_at(a, 2) == -1)
	assert(not run.can_step(R))
