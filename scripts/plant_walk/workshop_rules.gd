extends RefCounted
## 规则层只存运行时状态。一次 move 原子地完成推箱、走步、拨杆切换和电路结算。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")

var player: Vector2i
var boxes: Dictionary[Vector2i, bool] = {}
# 格子到落水时的推动方向。铺好后，地形仍然是深水，桥面允许正常通行和推箱。
var bridges: Dictionary[Vector2i, Vector2i] = {}
# 燃烧从 0 开始累计，冰面从 3 秒倒计时。灰烬不改变地图中的原始物件。
var burning: Dictionary[Vector2i, float] = {}
var ashes: Dictionary[Vector2i, bool] = {}
var ice: Dictionary[Vector2i, float] = {}
var won := false
var steps := 0

const _BURN_SECONDS := {"bush": 1.20, "dry_bush": 0.85}
const _ICE_SECONDS := 3.0
const _TIME_EPSILON := 1e-7
var _spawn: Vector2i
var _ash_order: Array[Vector2i] = []
var _rows: PackedStringArray
var _bounds: Rect2i
var _walls: Dictionary[Vector2i, bool] = {}
var _fixtures: Dictionary[Vector2i, String] = {}
var _levers: Dictionary[Vector2i, bool] = {}
var _inputs: Dictionary[Vector2i, int] = {}
var _power: Dictionary[int, bool] = {}
const _SIDES := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
# 每色独立建图，交叉格可对应两个网络。编号在全部颜色间连续分配。
var _networks: Dictionary = {}
var _distances: Dictionary = {}
var _channels: Array[int] = []
var _live: Dictionary[int, bool] = {}
# 有向边从元件的输入网指向输出网。网内保留每个输入的独立状态，只有普通门取全亮。
const _KINDS := ["and", "or", "not", "delay", "count", "latch"]
var _logic: Dictionary[Vector2i, Dictionary] = {}
var _order: Array[Vector2i] = []
var _totals: Dictionary[int, int] = {}
var _faults: Dictionary[int, bool] = {}
var _memory := PackedByteArray()
var _radio: Dictionary[Vector2i, Dictionary] = {}
var _radio_ports: Dictionary[Vector2i, bool] = {}
var _radio_gates: Dictionary[Vector2i, bool] = {}
var _history: Array[Dictionary] = []


func setup(data: Dictionary) -> void:
	_rows = data.rows.duplicate()
	_bounds = Rect2i(0, 0, _rows[0].length(), _rows.size())
	_spawn = data.spawn
	player = _spawn
	steps = 0
	won = false
	_history.clear()
	boxes.clear()
	bridges.clear()
	burning.clear()
	ashes.clear()
	_ash_order.clear()
	ice.clear()
	_walls.clear()
	_fixtures.clear()
	_levers.clear()
	_inputs.clear()
	_logic.clear()
	_radio.clear()
	for pos: Vector2i in data.walls:
		_walls[pos] = true
	for pos: Vector2i in data.objects:
		var kind: String = data.objects[pos]
		if kind == "box":
			boxes[pos] = true
			continue
		_fixtures[pos] = kind
		if kind.begins_with("lever"):
			_levers[pos] = false
		if _levers.has(pos) or kind.begins_with("plate"):
			_inputs[pos] = int(kind.right(1))
		elif kind in Store.RADIO:
			_radio[pos] = {
				"band": int(kind.right(2)), "tx": kind.begins_with("tx_"), "active": false,
				"neighbors": [], "peers": [], "error": "",
			}
		elif kind.get_slice("_", 0) in _KINDS and kind.right(2) in ["_g", "_b"]:
			var channel := 1 if kind.ends_with("_g") else 2
			_logic[pos] = {
				"input": channel, "output": 3 - channel, "active": false,
				"high": 0, "total": 0, "value": 0, "error": "",
			}
	_build_networks(data.get("wires", {}))
	_plan_logic()
	_plan_radio()
	_update_power()


func pressed(at: Vector2i) -> bool:
	if _levers.has(at):
		return _levers[at]
	return _inputs.has(at) and (player == at or boxes.has(at))


func has_radio() -> bool:
	return not _radio.is_empty()


func radio_at(pos: Vector2i) -> Dictionary:
	# 对外返回状态副本。只读列表在同档设备之间共享，绘制时不用反复复制所有对端。
	return _radio[pos].duplicate() if _radio.has(pos) else {}


func radio_linked(pos: Vector2i) -> bool:
	return _radio_ports.has(pos)


func _plan_radio() -> void:
	_radio_ports.clear()
	_radio_gates.clear()
	if not has_radio():
		return
	# 正号为产生器，负号为接收器。每台设备只检查四邻格，再按档位一次查出全部对端。
	var groups: Dictionary[int, Array] = {}
	var connected: Dictionary[int, bool] = {}
	for pos: Vector2i in _radio:
		var device := _radio[pos]
		var key: int = device.band if device.tx else -device.band
		if not groups.has(key):
			groups[key] = []
		groups[key].append(pos)
		for dir: Vector2i in _SIDES:
			var neighbor := pos + dir
			var valid: bool = _inputs.has(neighbor) if device.tx else _fixtures.get(neighbor, "").begins_with("gate")
			if valid:
				device.neighbors.append(neighbor)
				_radio_ports[neighbor] = true
				connected[key] = true
		device.neighbors.make_read_only()
	for key: int in groups:
		groups[key].make_read_only()
	var empty := []
	empty.make_read_only()
	for pos: Vector2i in _radio:
		var device := _radio[pos]
		var opposite: int = -device.band if device.tx else device.band
		device.peers = groups.get(opposite, empty)
		if device.neighbors.is_empty():
			device.error = "旁边缺开关或压板" if device.tx else "旁边缺闸门"
		elif device.peers.is_empty():
			device.error = "缺同档接收器" if device.tx else "缺同档产生器"
		elif not connected.has(opposite):
			device.error = "对端未接闸门" if device.tx else "对端未接输入"


func _update_radio() -> void:
	# 发射状态看本地输入，接收状态看整档广播。未连接的端口单独报告，不影响同档其他设备。
	_radio_gates.clear()
	var bands := 0
	for pos: Vector2i in _radio:
		var device := _radio[pos]
		if not device.tx:
			continue
		device.active = false
		for source: Vector2i in device.neighbors:
			if pressed(source):
				device.active = true
				bands |= 1 << device.band
				break
	for pos: Vector2i in _radio:
		var device := _radio[pos]
		if device.tx:
			continue
		device.active = (bands & (1 << device.band)) != 0
		if device.active:
			for gate: Vector2i in device.neighbors:
				_radio_gates[gate] = true


func _build_networks(wires: Dictionary) -> void:
	_networks.clear()
	_distances.clear()
	_channels.clear()
	_totals.clear()
	for channel: int in [1, 2]:
		var groups: Dictionary[Vector2i, int] = {}
		var distances: Dictionary[Vector2i, int] = {}
		var sources: Array[Vector2i] = []
		for start: Vector2i in wires:
			if groups.has(start) or (int(wires[start]) & channel) == 0:
				continue
			var id := _channels.size()
			_channels.append(channel)
			var cells: Array[Vector2i] = [start]
			groups[start] = id
			var head := 0
			while head < cells.size():
				var here := cells[head]
				head += 1
				var emitter: bool = _logic.has(here) and _logic[here].output == channel and wires[here] == 3
				if _inputs.get(here, 0) == channel or emitter:
					_totals[id] = _totals.get(id, 0) + 1
					sources.append(here)
					distances[here] = 0
				for dir: Vector2i in _SIDES:
					var next := here + dir
					if groups.has(next) or (int(wires.get(next, 0)) & channel) == 0:
						continue
					groups[next] = id
					cells.append(next)
		if groups.is_empty():
			continue
		# 多源广度优先搜索沿导线传播，只计算一次。无输入的孤线保持距离 -1。
		var cursor := 0
		while cursor < sources.size():
			var here := sources[cursor]
			cursor += 1
			for dir: Vector2i in _SIDES:
				var next := here + dir
				if groups.has(next) and not distances.has(next):
					distances[next] = distances[here] + 1
					sources.append(next)
		_networks[channel] = groups
		_distances[channel] = distances


func wired(channel: int) -> bool:
	return _networks.has(channel)


func network_at(pos: Vector2i, channel: int) -> int:
	return _networks[channel].get(pos, -1) if wired(channel) else -1


func distance_at(pos: Vector2i, channel: int) -> int:
	return _distances[channel].get(pos, -1) if wired(channel) else -1


func live_at(pos: Vector2i, channel: int) -> bool:
	return _live.get(network_at(pos, channel), false)


func logic_at(pos: Vector2i) -> Dictionary:
	return _logic[pos].duplicate() if _logic.has(pos) else {}


func _plan_logic() -> void:
	_order.clear()
	_faults.clear()
	var outgoing: Dictionary[int, Array] = {}
	var pending := PackedInt32Array()
	pending.resize(_channels.size())
	pending.fill(0)
	for pos: Vector2i in _logic:
		var chip := _logic[pos]
		var src := network_at(pos, chip.input)
		var dst := network_at(pos, chip.output)
		chip.total = _totals.get(src, 0)
		if src < 0 or dst < 0:
			chip.error = "缺少金线" if network_at(pos, 1) < 0 else "缺少蓝线"
			if src < 0 and dst < 0:
				chip.error = "缺少双线"
			if dst >= 0:
				_faults[dst] = true
			continue
		if not outgoing.has(src):
			outgoing[src] = []
		outgoing[src].append(pos)
		pending[dst] += 1

	# 逐网拓扑排序。同网所有元件都已输出，才轮到下一网读信号。
	var queue: Array[int] = []
	for id in pending.size():
		if pending[id] == 0:
			queue.append(id)
	var cursor := 0
	while cursor < queue.size():
		var src := queue[cursor]
		cursor += 1
		for pos: Vector2i in outgoing.get(src, []):
			var chip := _logic[pos]
			var dst := network_at(pos, chip.output)
			if _faults.has(src):
				chip.error = "上游异常"
			elif chip.total == 0:
				chip.error = "没有输入"
			else:
				_order.append(pos)
			if not chip.error.is_empty():
				_faults[dst] = true
			pending[dst] -= 1
			if pending[dst] == 0:
				queue.append(dst)

	# 未处理的网只可能在环路上或由环路供电。断开整条受影响的路径，防止非门误亮。
	for pos: Vector2i in _logic:
		var chip := _logic[pos]
		var src := network_at(pos, chip.input)
		if src >= 0 and pending[src] > 0 and chip.error.is_empty():
			chip.error = "线路有环"
			_faults[network_at(pos, chip.output)] = true
	_memory.resize(_order.size())
	_memory.fill(0)


func _evaluate(index: int, high: int, advance: bool, tick_delay: bool) -> bool:
	var pos := _order[index]
	var chip := _logic[pos]
	var full: bool = high == chip.total
	var rising: bool = full and chip.high < chip.total
	chip.high = high
	var kind := _fixtures[pos].get_slice("_", 0)
	match kind:
		"and":
			chip.active = full
		"or":
			chip.active = high > 0
		"not":
			chip.active = high == 0
		"delay":
			if advance:
				if rising or not full:
					_memory[index] = 0
				elif tick_delay:
					_memory[index] = mini(2, _memory[index] + 1)
			chip.active = _memory[index] == 2
		"count":
			if advance and rising:
				_memory[index] = (_memory[index] + 1) % 4
			chip.active = _memory[index] == 3
		"latch":
			if advance and rising:
				_memory[index] = 1 - _memory[index]
			chip.active = _memory[index] == 1
	chip.value = _memory[index] if kind in ["delay", "count"] else int(chip.active)
	return chip.active


func _update_power(advance := false, tick_delay := true) -> void:
	_power.clear()
	_live.clear()
	if has_radio():
		_update_radio()
	var highs: Dictionary[int, int] = {}
	for pos: Vector2i in _inputs:
		var channel := _inputs[pos]
		if not wired(channel):
			# 放入第一台无线设备后，取消所有隐式同号联动。显式布线仍正常结算。
			if not has_radio():
				_power[channel] = _power.get(channel, true) and pressed(pos)
			continue
		var id := network_at(pos, channel)
		if id >= 0 and pressed(pos):
			highs[id] = highs.get(id, 0) + 1
	for i in _order.size():
		var pos := _order[i]
		var chip := _logic[pos]
		var src := network_at(pos, chip.input)
		if _evaluate(i, highs.get(src, 0), advance, tick_delay):
			var dst := network_at(pos, chip.output)
			highs[dst] = highs.get(dst, 0) + 1
	for pos: Vector2i in _logic:
		var chip := _logic[pos]
		if not chip.error.is_empty():
			chip.high = highs.get(network_at(pos, chip.input), 0)
	for id: int in _totals:
		if not _faults.has(id) and highs.get(id, 0) == _totals[id]:
			_live[id] = true
			_power[_channels[id]] = true


func powered(channel: int) -> bool:
	# 只接了门、没有输入的线路不通电。
	return _power.get(channel, false)


func gate_powered(pos: Vector2i) -> bool:
	var kind: String = _fixtures.get(pos, "")
	if not kind.begins_with("gate"):
		return false
	var channel := int(kind.right(1))
	if _radio_gates.has(pos) or live_at(pos, channel):
		return true
	return not has_radio() and not wired(channel) and powered(channel)


func gate_open(at: Vector2i) -> bool:
	# 失电后保留被占住的门，不能让防夹状态反过来给其他门供电。
	if player == at or boxes.has(at):
		return _fixtures.get(at, "").begins_with("gate")
	return gate_powered(at)


func is_deep(pos: Vector2i) -> bool:
	return _bounds.has_point(pos) and _rows[pos.y][pos.x] == "D"


func burn_duration(pos: Vector2i) -> float:
	return _BURN_SECONDS.get(_fixtures.get(pos, ""), 0.0)


func ignite(pos: Vector2i) -> bool:
	if won or burning.has(pos) or ashes.has(pos) or burn_duration(pos) <= 0.0:
		return false
	_remember_action()
	burning[pos] = 0.0
	return true


func freeze_cross() -> void:
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var pos := player + offset
		if _bounds.has_point(pos) and not _walls.has(pos) and not bridges.has(pos):
			if _rows[pos.y][pos.x] in ["p", "P", "D"]:
				ice[pos] = _ICE_SECONDS


func advance_time(delta: float) -> bool:
	if delta <= 0.0 or not is_finite(delta) or (burning.is_empty() and ice.is_empty()):
		return false
	var changed := false
	for pos: Vector2i in burning.keys():
		burning[pos] += delta
		if burning[pos] + _TIME_EPSILON >= burn_duration(pos):
			burning.erase(pos)
			ashes[pos] = true
			_ash_order.append(pos)
			changed = true
	var slipped := false
	for pos: Vector2i in ice.keys():
		ice[pos] -= delta
		if ice[pos] <= _TIME_EPSILON:
			ice.erase(pos)
			changed = true
			if pos == player and is_deep(pos) and not bridges.has(pos):
				slipped = true
	if slipped:
		player = _safe_return()
		# 回到压板会触发电路，但不重复拨动开关、增加步数或推进延时器。
		_update_power(true, false)
	return changed


func blocks_shot(pos: Vector2i) -> bool:
	if not _bounds.has_point(pos) or _walls.has(pos) or boxes.has(pos):
		return true
	var kind: String = _fixtures.get(pos, "")
	if _BURN_SECONDS.has(kind):
		return not ashes.has(pos)
	return kind.begins_with("gate") and not gate_open(pos)


func _clear(at: Vector2i, pushing := false) -> bool:
	if blocks_shot(at):
		return false
	return pushing or not is_deep(at) or bridges.has(at) or ice.has(at)


func _safe_floor(pos: Vector2i) -> bool:
	return (not is_deep(pos) or bridges.has(pos)) and not blocks_shot(pos)


func _safe_return() -> Vector2i:
	# 优先回到来路，避免穿过深水到达从未去过的对岸。跳过已经关闭的闸门。
	for i in range(_history.size() - 1, -1, -1):
		var pos: Vector2i = _history[i].origin
		if _safe_floor(pos):
			return pos
	if _safe_floor(_spawn):
		return _spawn
	var nearest := _spawn
	var distance := _bounds.size.length_squared() + 1
	for y in _bounds.size.y:
		for x in _bounds.size.x:
			var pos := Vector2i(x, y)
			var d := pos.distance_squared_to(player)
			if d < distance and _safe_floor(pos):
				nearest = pos
				distance = d
	return nearest


func can_step(dir: Vector2i) -> bool:
	if won or dir == Vector2i.ZERO or abs(dir.x) > 1 or abs(dir.y) > 1:
		return false
	var dest := player + dir
	if dir.x != 0 and dir.y != 0:
		return _clear(dest) and _clear(player + Vector2i(dir.x, 0)) and _clear(player + Vector2i(0, dir.y))
	if boxes.has(dest):
		return _clear(dest + dir, true)
	return _clear(dest)


func _remember_action(dir := Vector2i.ZERO, pushed := false, built := false) -> void:
	# 计时器随最近的一次移动或点火一起撤销。已烧完的物件只存顺序下标。
	var step := {
		"origin": player, "dir": dir, "pushed": pushed, "built": built,
		"memory": _memory.duplicate(), "ash_count": _ash_order.size(),
	}
	if not burning.is_empty():
		step.burning = burning.duplicate()
	if not ice.is_empty():
		step.ice = ice.duplicate()
	_history.append(step)


func move(dir: Vector2i) -> bool:
	if not can_step(dir):
		return false
	var dest := player + dir
	var pushed := boxes.has(dest)
	var ahead := dest + dir
	var built := pushed and is_deep(ahead) and not bridges.has(ahead)
	_remember_action(dir, pushed, built)
	if pushed:
		boxes.erase(dest)
		if built:
			ice.erase(ahead)
			bridges[ahead] = dir
		else:
			boxes[ahead] = true
	player = dest
	steps += 1
	if _levers.has(player):
		_levers[player] = not _levers[player]
	_update_power(true)
	won = _fixtures.get(player, "") == "goal"
	return true


func undo() -> bool:
	if _history.is_empty():
		return false
	var step: Dictionary = _history.pop_back()
	var dir: Vector2i = step.dir
	# 融冰可能已经改变当前位置。用操作发生时的坐标还原推箱和开关。
	player = step.origin
	if dir != Vector2i.ZERO:
		var dest := player + dir
		if _levers.has(dest):
			_levers[dest] = not _levers[dest]
		if step.pushed:
			if step.built:
				bridges.erase(dest + dir)
			else:
				boxes.erase(dest + dir)
			boxes[dest] = true
		steps -= 1
	while _ash_order.size() > step.ash_count:
		ashes.erase(_ash_order.pop_back())
	burning.assign(step.get("burning", {}))
	ice.assign(step.get("ice", {}))
	_memory = step.memory
	won = false
	_update_power()
	return true
