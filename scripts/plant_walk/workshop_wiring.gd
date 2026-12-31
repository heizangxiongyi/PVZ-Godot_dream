extends RefCounted
## 工坊导线的画笔和接线检查。连通性和实际通断统一查询试玩规则。
const GOLD := Color("#ffcd53")
const BLUE := Color("#57e4ff")
const PARTS := {
	"and":["与门","所有输入都亮时输出。"],
	"or":["或门","任意一个输入亮起就输出。"],
	"not":["非门","输入全部熄灭时输出。没有接入信号时保持关闭。"],
	"delay":["延时器","输入全亮后，再走两步才输出。断电时立即清零。"],
	"count":["计数器","输入每次从未全亮变为全亮计一次。第三次接通，第四次清零。"],
	"latch":["锁存器","输入每次从未全亮变为全亮时切换输出。松开后仍保留状态。"],
}


static func is_part(key: String) -> bool:
	return key.right(2) in ["_g","_b"] and PARTS.has(key.get_slice("_",0))


static func part_title(key: String) -> String:
	return PARTS[key.get_slice("_",0)][0]


static func direction(key: String) -> String:
	return "金入蓝出" if key.ends_with("_g") else "蓝入金出"


static func status(key: String, data: Dictionary, editing: bool) -> String:
	var prefix := part_title(key)+"    "+direction(key)
	if not data.error.is_empty():
		return prefix+"    "+data.error
	if editing:
		return prefix+"    共 %d 个输入" % data.total
	var out := "输出已开" if data.active else "输出已关"
	var progress := ""
	if key.begins_with("count_"):
		progress = "计数 %d/3    " % data.value
	elif key.begins_with("delay_"):
		progress = "延时 %d/2    " % data.value
	return "%s    输入 %d/%d    %s%s" % [prefix,data.high,data.total,progress,out]


static func color(channel: int) -> Color:
	return GOLD if channel == 1 else BLUE


static func is_terminal(key: String, channel: int) -> bool:
	var number := str(channel)
	return key in ["plate"+number,"lever"+number,"gate"+number]


static func endpoints(objects: Dictionary, channel: int, rules = null) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for pos: Vector2i in objects:
		if is_terminal(objects[pos],channel) or is_part(objects[pos]):
			if rules != null and rules.radio_linked(pos) and rules.network_at(pos,channel)<0:
				continue
			found.append(pos)
	return found


# 拖动过快或斜向移动时也要保持四邻接。按 Shift 时只拐一次弯。
static func path(first: Vector2i, last: Vector2i, elbow := false) -> Array[Vector2i]:
	var cells: Array[Vector2i] = [first]
	var delta := last-first
	var length := maxi(absi(delta.x),absi(delta.y))
	var prev := first
	for i in range(1,length+1):
		var p := first + Vector2i((Vector2(delta)*i/length).round())
		if elbow:
			p = first + Vector2i(signi(delta.x)*mini(absi(delta.x),i),0)
		if p.x != prev.x and p.y != prev.y:
			cells.append(Vector2i(p.x,prev.y))
		if p != prev:
			cells.append(p)
		prev = p
	if elbow:
		for i in absi(delta.y):
			cells.append(Vector2i(last.x,first.y+signi(delta.y)*(i+1)))
	return cells


## 把每组已接通的端点和整段导线视作一个整体。优先补最近的缺口，
## 再比较两种拐弯方向。已经连好的线路不会被拉一条直线抄近路。
static func connect_all(nodes: Array[Vector2i], blocked: Dictionary, wires: Dictionary, channel: int, rules) -> Array[Vector2i]:
	var line: Array[Vector2i] = []
	if nodes.size() < 2:
		return line
	var groups := {}
	nodes.sort_custom(func(a: Vector2i,b: Vector2i): return a.y<b.y or (a.y==b.y and a.x<b.x))
	var isolated := -1
	for pos in nodes:
		var net: int = rules.network_at(pos,channel)
		if net >= 0:
			groups[net] = []
		else:
			groups[isolated] = [pos]
			isolated -= 1
	if groups.size() == 1:
		return line
	for pos: Vector2i in wires:
		var net: int = rules.network_at(pos,channel)
		if net >= 0 and groups.has(net):
			groups[net].append(pos)
	var tree := {}
	var first: int = groups.keys()[0]
	var added: Array = groups[first]
	groups.erase(first)
	for cell in added:
		tree[cell] = true
	# 每组只比较新并入的格子，保留上一轮找到的最近点。
	var nearest := {}
	while not groups.is_empty():
		var best := 100000
		var target := 0
		for id: int in groups:
			var dist: int = nearest[id].distance if nearest.has(id) else 100000
			for p: Vector2i in groups[id]:
				for q: Vector2i in added:
					var gap := absi(p.x-q.x)+absi(p.y-q.y)
					if gap < dist:
						dist = gap
						nearest[id] = {"distance":gap,"origin":q,"end":p}
			if dist < best:
				best = dist
				target = id
		var pair: Dictionary = nearest[target]
		var a := path(pair.origin,pair.end,true)
		var b := path(pair.end,pair.origin,true)
		var chosen := a if _cost(a,blocked,wires,channel)<=_cost(b,blocked,wires,channel) else b
		added = []
		for cell: Vector2i in chosen + groups[target]:
			if not tree.has(cell):
				tree[cell] = true
				added.append(cell)
		groups.erase(target)
	line.assign(tree.keys())
	return line


static func _cost(cells: Array[Vector2i], walls: Dictionary, wires: Dictionary, channel: int) -> int:
	var score := 0
	for pos in cells:
		if walls.has(pos) or walls.has(pos + Vector2i.DOWN):
			score += 3
		if not (wires.get(pos,0) & channel):
			score += 1
	return score


static func diagnose(objects: Dictionary, channel: int, rules) -> Dictionary:
	var nodes := endpoints(objects,channel)
	var missing := []
	var cut := []
	var faults := []
	var receivers := 0
	var sources := 0
	var high := 0
	var gates := 0
	var networks := {}
	var on := 0
	var wired: bool = rules.wired(channel)
	for at in nodes:
		var is_gate: bool = objects[at].begins_with("gate")
		if is_part(objects[at]):
			var info: Dictionary = rules.logic_at(at)
			if info.input == channel:
				receivers += 1
			else:
				sources += 1
				if info.active:
					high += 1
			if not info.error.is_empty():
				faults.append(at)
			var group: int = rules.network_at(at,channel)
			if group >= 0:
				networks[group] = true
			continue
		if is_gate:
			gates += 1
			if rules.gate_powered(at):
				on += 1
		else:
			sources += 1
			if rules.pressed(at) and (not wired or rules.radio_linked(at) or rules.network_at(at,channel) >= 0):
				high += 1
		if rules.radio_linked(at):
			continue
		if not wired:
			if rules.has_radio():
				missing.append(at)
			continue
		var net: int = rules.network_at(at,channel)
		if net < 0:
			missing.append(at)
		elif rules.distance_at(at,channel)<0:
			cut.append(at)
		else:
			networks[net] = true
	var summary := ""
	if nodes.is_empty():
		summary = "请先放置 %d 号开关或压板和闸门" % channel
	elif not faults.is_empty():
		summary = "%d 个元件接线异常 · %s" % [faults.size(),rules.logic_at(faults[0]).error]
	elif not wired and not rules.has_radio():
		summary = "同号联动    %d 个输入 · %d 扇门" % [sources,gates]
	elif missing.size() or cut.size():
		var warnings := PackedStringArray()
		if not missing.is_empty():
			warnings.append("%d 个机关未接线" % missing.size())
		if not cut.is_empty():
			warnings.append("%d 扇门没连到开关或压板" % cut.size())
		summary = " · ".join(warnings)
	elif rules.has_radio() and not wired:
		summary = "无线连接    %d 个输入 · %d 扇门" % [sources,gates]
	elif receivers > 0:
		summary = "%d 组线路 · %d 个信号源 · %d 个接收元件" % [networks.size(),sources,receivers]
	elif not gates:
		summary = "已接线，尚未放置同号闸门"
	else:
		summary = "%d 组线路 · %d 个输入 · %d 扇门" % [networks.size(),sources,gates]
	return {"summary":summary, "missing":missing, "cut":cut, "faults":faults, "gates":gates, "on":on,
			"receivers":receivers, "sources":sources, "high":high}


static func draw_mini(canvas: CanvasItem, rect: Rect2, mask: int, links: Dictionary, at: Vector2i) -> void:
	for channel in [1,2]:
		if not (mask & channel):
			continue
		var tint := color(channel)
		var center := rect.get_center()
		var thickness := maxf(1.0,rect.size.x*0.09)
		for dir: Vector2i in [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]:
			if links.get(at+dir,0) & channel:
				var stop := center + Vector2(dir)*rect.size.x*0.51
				canvas.draw_line(center,stop,Color("#263136"),thickness*2,true)
				canvas.draw_line(center,stop,tint,thickness,true)
		canvas.draw_circle(center,thickness*1.5,Color("#263136"),true,-1,true)
		canvas.draw_circle(center,thickness,tint,true,-1,true)
