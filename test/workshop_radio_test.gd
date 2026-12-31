extends "res://test/workshop_test_tree.gd"
## godot --headless --script res://test/workshop_radio_test.gd
const Rules := preload("res://scripts/plant_walk/workshop_rules.gd")
const R := Vector2i.RIGHT
const D := Vector2i.DOWN
const START := Vector2i(1, 3)
const SOURCE := Vector2i(2, 3)
const TX := Vector2i(3, 3)
const RX := Vector2i(9, 3)
const GATE := Vector2i(10, 3)


func _initialize() -> void:
	_bands()
	_isolation()
	_broadcast()
	_boxes()
	_occupied()
	_wired()
	_legacy()
	print("WORKSHOP_RADIO_OK")
	quit()


func _board(objects: Dictionary) -> Dictionary:
	var rows := PackedStringArray()
	for y in 7:
		rows.append("g".repeat(13))
	return {"rows": rows, "walls": [], "spawn": START, "objects": objects}


func _bands() -> void:
	var run := Rules.new()
	for band in range(1, 17):
		var data := _board({
			SOURCE: "plate1", TX: "tx_%02d" % band, RX: "rx_%02d" % band, GATE: "gate2",
		})
		for y in 7:
			data.rows[y] = "ggggggDgggggg"
			data.walls.append(Vector2i(5, y))
		run.setup(data)
		assert(run.has_radio() and run.radio_at(SOURCE).is_empty())
		assert(run.radio_linked(SOURCE) and run.radio_linked(GATE))
		assert(not run.radio_linked(TX) and not run.radio_linked(RX))
		var tx := run.radio_at(TX)
		var rx := run.radio_at(RX)
		assert(tx.tx and not rx.tx and tx.band == band and rx.band == band)
		assert(tx.neighbors == [SOURCE] and rx.neighbors == [GATE])
		assert(tx.peers == [RX] and rx.peers == [TX])
		assert(tx.error.is_empty() and rx.error.is_empty())
		assert(not tx.active and not rx.active and not run.gate_open(GATE))
		tx.active = true
		assert(not run.radio_at(TX).active)
		assert(run.move(R) and run.radio_at(TX).active and run.radio_at(RX).active)
		assert(run.gate_powered(GATE) and run.gate_open(GATE))
		assert(not run.gate_powered(SOURCE) and not run.gate_open(SOURCE))
		# 步入产生器不会代替压板，撤回到压板后立即再次供电。
		assert(run.move(R) and run.player == TX and not run.gate_open(GATE))
		assert(run.undo() and run.gate_open(GATE))
		assert(run.undo() and not run.gate_powered(GATE) and not run.undo())


func _isolation() -> void:
	var run := Rules.new()
	# 同号的开关和闸门也不能绕过无线配置。分别覆盖隔一格、对角、单端未接。
	for pair: Array in [[TX + R, RX - R], [TX - D, RX + D], [TX + R, RX], [TX, RX - R]]:
		var tx: Vector2i = pair[0]
		var rx: Vector2i = pair[1]
		run.setup(_board({SOURCE: "lever1", tx: "tx_04", rx: "rx_04", GATE: "gate1"}))
		assert(run.radio_linked(SOURCE) == (tx == TX))
		assert(run.radio_linked(GATE) == (rx == RX))
		assert(not run.radio_at(tx).error.is_empty() and not run.radio_at(rx).error.is_empty())
		assert(run.radio_at(tx).peers == [rx] and run.radio_at(rx).peers == [tx])
		assert(run.move(R) and run.pressed(SOURCE) and not run.gate_open(GATE))
		assert(not run.powered(1) and not run.gate_powered(GATE))
	run.setup(_board({SOURCE: "lever1", TX: "tx_01", RX: "rx_16", GATE: "gate1"}))
	assert(run.radio_linked(SOURCE) and run.radio_linked(GATE))
	assert(run.radio_at(TX).peers.is_empty() and run.radio_at(RX).peers.is_empty())
	assert(not run.radio_at(TX).error.is_empty() and not run.radio_at(RX).error.is_empty())
	assert(run.move(R) and run.radio_at(TX).active and not run.radio_at(RX).active)
	assert(not run.gate_powered(GATE))
	run.setup(_board({SOURCE: "lever1", TX: "rx_01", RX: "tx_01", GATE: "gate1"}))
	assert(not run.radio_linked(SOURCE) and not run.radio_linked(GATE))
	assert(run.move(R) and not run.gate_open(GATE))
	# 两台设备本身都能走过，但走过不会广播。
	run.setup(_board({SOURCE: "tx_01", TX: "rx_01", SOURCE - D: "lever1", TX + D: "gate1"}))
	assert(run.move(R) and run.move(R) and not run.gate_open(TX + D))
	assert(run.move(-D) and run.move(-R) and run.gate_open(TX + D))


func _broadcast() -> void:
	var run := Rules.new()
	var other_tx := Vector2i(6, 3)
	var other_rx := Vector2i(9, 5)
	var isolated := Vector2i(11, 4)
	var data := _board({
		SOURCE: "lever1", TX: "tx_16", TX - D: "plate2",
		other_tx: "tx_16", other_tx - R: "lever2",
		RX: "rx_16", other_rx: "rx_16",
		GATE: "gate1", RX - R: "gate2", RX + D: "gate2", RX - D: "gate1", other_rx + R: "gate2",
		Vector2i(0, 0): "tx_16", Vector2i(12, 0): "rx_16",
		Vector2i(5, 4): "tx_15", Vector2i(11, 3): "rx_15", isolated: "gate2",
	})
	run.setup(data)
	assert(run.radio_at(TX).neighbors.size() == 2 and run.radio_at(RX).neighbors.size() == 4)
	assert(run.radio_at(TX).peers.size() == 3 and run.radio_at(RX).peers.size() == 3)
	assert(run.radio_at(TX).error.is_empty() and run.radio_at(other_rx).error.is_empty())
	assert(not run.radio_at(Vector2i(0, 0)).error.is_empty())
	assert(not run.radio_at(Vector2i(12, 0)).error.is_empty())
	assert(run.move(R) and run.radio_at(TX).active and not run.radio_at(other_tx).active)
	for gate: Vector2i in [GATE, RX - R, RX + D, RX - D, other_rx + R]:
		assert(run.gate_powered(gate))
	assert(not run.gate_powered(isolated))
	assert(run.move(R) and run.move(-R) and not run.gate_powered(GATE))
	# 同一台产生器的异色压板也能发信。
	assert(run.move(R) and run.move(-D) and run.gate_powered(GATE))
	assert(run.move(D) and not run.gate_powered(GATE))
	# 第二个开关同时连接 15 档和 16 档，两个档位可共同控制同一扇门。
	assert(run.move(R) and run.move(R) and run.player == other_tx - R)
	assert(not run.radio_at(TX).active and run.radio_at(other_tx).active)
	assert(run.gate_powered(GATE) and run.gate_powered(isolated) and run.gate_powered(other_rx + R))
	for i in 3:
		assert(run.move(-R))
	assert(run.radio_at(TX).active and run.radio_at(other_tx).active)
	for i in 3:
		assert(run.move(R))
	assert(run.gate_powered(GATE) and not run.gate_powered(isolated))
	assert(run.undo() and run.gate_powered(isolated))
	run.setup(data)
	assert(not run.gate_powered(GATE) and not run.gate_powered(isolated) and not run.undo())


func _boxes() -> void:
	var run := Rules.new()
	run.setup(_board({SOURCE: "box", TX: "plate2", TX - D: "tx_02", RX: "rx_02", GATE: "gate1"}))
	assert(run.move(R) and run.boxes.has(TX) and run.gate_powered(GATE))
	# 木箱离开的一步玩家仍站在压板上，不能提前断电。
	assert(run.move(R) and run.player == TX and run.gate_powered(GATE))
	assert(run.move(R) and not run.gate_powered(GATE))
	assert(run.undo() and run.undo() and run.boxes.has(TX) and run.gate_powered(GATE))
	assert(run.undo() and run.boxes.has(SOURCE) and not run.gate_open(GATE))


func _occupied() -> void:
	var run := Rules.new()
	run.setup(_board({
		SOURCE: "plate1", SOURCE - D: "tx_05", TX: "gate2",
		TX + D: "rx_05", TX + R + D: "gate1",
	}))
	assert(run.move(R) and run.gate_powered(TX) and run.gate_powered(TX + R + D))
	assert(run.move(R) and run.player == TX and run.gate_open(TX))
	assert(not run.gate_powered(TX) and not run.gate_open(TX + R + D))
	assert(run.move(R) and not run.gate_open(TX) and not run.move(-R))
	assert(run.undo() and run.gate_open(TX) and not run.gate_powered(TX))
	assert(run.undo() and run.gate_powered(TX))
	var gate := TX + R
	run.setup(_board({
		SOURCE: "lever1", SOURCE - D: "tx_09", TX: "box", gate: "gate1",
		gate + D: "rx_09", gate + R + D: "gate2",
	}))
	assert(run.move(R) and run.move(R) and run.boxes.has(gate))
	assert(run.move(-R) and not run.gate_powered(gate) and run.gate_open(gate))
	assert(not run.gate_open(gate + R + D))
	assert(run.undo() and run.gate_powered(gate) and run.boxes.has(gate))


func _wired() -> void:
	var run := Rules.new()
	var direct := GATE + R
	var unrelated := Vector2i(11, 1)
	var data := _board({
		SOURCE: "lever1", TX: "tx_10", RX: "rx_10", GATE: "gate2",
		SOURCE + D: "lever2", direct: "gate2", unrelated: "gate1",
	})
	data.wires = {GATE: 2, direct: 2}
	for x in range(SOURCE.x, direct.x + 1):
		data.wires[Vector2i(x, 4)] = 2
	run.setup(data)
	assert(run.radio_linked(GATE) and not run.radio_linked(direct))
	assert(run.move(R) and run.gate_powered(GATE) and not run.live_at(GATE, 2))
	assert(not run.gate_powered(unrelated) and not run.gate_powered(direct))
	assert(run.move(D) and run.live_at(GATE, 2) and run.gate_powered(direct))
	assert(run.move(-D) and not run.radio_at(RX).active and run.gate_powered(GATE))
	assert(run.move(D) and not run.gate_powered(GATE) and not run.gate_powered(direct))
	assert(run.undo() and run.gate_powered(GATE) and not run.radio_at(RX).active)


func _legacy() -> void:
	var run := Rules.new()
	var data := _board({SOURCE: "lever1", TX: "tx_12", RX: "rx_12", GATE: "gate1"})
	run.setup(data)
	assert(run.move(R) and run.gate_powered(GATE))
	data.objects.erase(RX)
	run.setup(data)
	assert(run.has_radio() and run.move(R) and not run.gate_open(GATE))
	data.objects.erase(TX)
	run.setup(data)
	assert(not run.has_radio() and not run.radio_linked(SOURCE) and not run.radio_linked(GATE))
	assert(run.radio_at(TX).is_empty() and not run.gate_powered(GATE))
	assert(run.move(R) and run.powered(1) and run.gate_powered(GATE))
	assert(run.undo() and not run.gate_open(GATE))
