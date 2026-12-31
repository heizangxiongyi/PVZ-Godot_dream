extends RefCounted
## 示例也使用编辑器的普通地图格式。每次创建独立副本，不共享运行状态。


static func all_maps() -> Array[Dictionary]:
	return [_courtyard(), _terrace(), _moonlight(), _brook(), _sluice(), _crossing(),
			_twin_keys(), _moon_locks(), _bell(), _beacon(), _bands(), _frost_and_flame()]


static func _courtyard() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in 13:
		if x != 6:
			walls.append(Vector2i(x, 3))
	return {
		"name": "花园初开",
		"hint": "让箱子替你压住踏板，沿石路穿过门，抵达终点。",
		"rows": PackedStringArray([
			"fgppgggggppgf",
			"fgppgmmmgppgf",
			"ggggggmgggggg",
			"ggggggmgggggg",
			"fgggggmgggggf",
			"gggccccgggggg",
			"gggcgggggpppg",
			"fggcgggggpppg",
			"ffgggggfgpppg",
		]),
		"spawn": Vector2i(3, 7),
		"walls": walls,
		"objects": {
			Vector2i(3, 6): "box",
			Vector2i(3, 5): "plate1",
			Vector2i(6, 3): "gate1",
			Vector2i(6, 1): "goal",
		},
	}


static func _terrace() -> Dictionary:
	var walls: Array[Vector2i] = [Vector2i(6, 5), Vector2i(8, 5)]
	for x in 15:
		if x != 7:
			walls.append(Vector2i(x, 3))
	return {
		"name": "双锁花台",
		"hint": "两块同色踏板要同时受压。推第二只箱子时，记得留出转身的位置。",
		"rows": PackedStringArray([
			"ffgggggggggggff",
			"gggpppmmmpppggg",
			"gggpppgmgpppggg",
			"gggggggmggggggg",
			"fggggggmggggggf",
			"ggccccgmgggggff",
			"gggggggmmcccggg",
			"fggggggggcggggf",
			"ffgggggggggggff",
		]),
		"spawn": Vector2i(2, 5),
		"walls": walls,
		"objects": {
			Vector2i(3, 5): "box", Vector2i(11, 6): "box",
			Vector2i(5, 5): "plate1", Vector2i(9, 5): "plate1",
			Vector2i(7, 3): "gate1", Vector2i(7, 1): "goal",
		},
	}


static func _moonlight() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in 17:
		if x != 13:
			walls.append(Vector2i(x, 3))
		if x != 4 and x != 11:
			walls.append(Vector2i(x, 6))
	for y in range(7, 10):
		walls.append(Vector2i(8, y))
	return {
		"name": "月池回廊",
		"hint": "踩上开关可切换状态。先打开回廊，再让第二组开关和踏板同时生效。",
		"rows": PackedStringArray([
			"NNPPPPwPPPNNNNNNN",
			"NNPPPPwwwwwkkkNNN",
			"NNPPPPwPPPNNNkNNN",
			"NNNNNNNNNNNNNkNNN",
			"NNNNkkkkkkkkkkNNN",
			"NNNNkNNNNNNkNNNNN",
			"NNNNkNNNNNNkNNNNN",
			"NNNNkNNNNNNkNNNNN",
			"NNkkkkNNNNNkkkkNN",
			"NNNNNNNNNNNNNNNNN",
		]),
		"spawn": Vector2i(5, 8),
		"walls": walls,
		"objects": {
			Vector2i(2, 8): "lever1",
			Vector2i(4, 6): "gate1", Vector2i(11, 6): "gate1",
			Vector2i(8, 4): "lever2", Vector2i(14, 8): "plate2",
			Vector2i(12, 8): "box", Vector2i(13, 3): "gate2",
			Vector2i(13, 1): "goal",
		},
	}


static func _brook() -> Dictionary:
	return {
		"name": "溪畔第一桥",
		"hint": "向右把木箱推进深水，踩着浮桥去对岸找星星。",
		"rows": PackedStringArray([
			"ffgsDDDDsggff",
			"fggsDDDDsgggf",
			"ggggsDDDsgmmg",
			"gggggsDsggmgg",
			"fggwwwDwwwmgg",
			"gggggsDsggggf",
			"ggggsDDDsgggg",
			"fggsDDDDDsggf",
			"ffgsDDDDsggff",
		]),
		"spawn": Vector2i(4, 4),
		"walls": [],
		"objects": {Vector2i(5, 4): "box", Vector2i(10, 2): "goal"},
	}


static func _sluice() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in range(10, 17):
		if x != 13:
			walls.append(Vector2i(x, 3))
	return {
		"name": "双桥水闸",
		"hint": "把第二只箱子推过第一格浮桥。别忘了两岸的开关和踏板。",
		"rows": PackedStringArray([
			"ffggsDDDDDsffffff",
			"fgggsDDDDDsmmmmmf",
			"gggggsDDDDsggmggg",
			"gggggsDDDDsggmggg",
			"ggggggsDDsgggmggg",
			"ggmmmmgDDggggmggg",
			"fgmwwwwDDwwcccgff",
			"ggggggsDDsggggggg",
			"fgggssDDDDssggggf",
			"ffgsDDDDDDDDsggff",
		]),
		"spawn": Vector2i(5, 6),
		"walls": walls,
		"objects": {
			Vector2i(6, 6): "box", Vector2i(3, 6): "box", Vector2i(11, 6): "box",
			Vector2i(2, 5): "lever2", Vector2i(13, 6): "plate2",
			Vector2i(13, 3): "gate2", Vector2i(13, 1): "goal",
		},
	}


static func _crossing() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in 17:
		if x != 4:
			walls.append(Vector2i(x, 3))
		# 两处水槽留出明线。水槽纵深两格，单个木箱无法架桥绕过金门。
		if x not in [1, 2, 3, 7, 8, 9, 12]:
			walls.append(Vector2i(x, 6))
	var wires := {}
	for x in range(4, 13):
		wires[Vector2i(x, 8)] = 1
	for y in range(6, 8):
		wires[Vector2i(12, y)] = 1
	for y in range(4, 10):
		wires[Vector2i(2, y)] = 2
		wires[Vector2i(8, y)] = 3 if y == 8 else 2
	for x in range(3, 8):
		wires[Vector2i(x, 9)] = 2
	for x in range(3, 5):
		wires[Vector2i(x, 4)] = 2
	wires[Vector2i(4, 3)] = 2
	return {
		"name": "交错花园",
		"hint": "右推箱子点亮金线，穿门后踩蓝开关。两色导线交叉处互不通电。",
		"rows": PackedStringArray([
			"ffggggggppppgggff",
			"fggmmmggppppggggf",
			"ggggmgggggggggggg",
			"ggggmgggggggggggg",
			"ggkkkmmmkkkkkgggf",
			"gDDDgggDDDggmgggf",
			"gDDDgggDDDggmgggg",
			"ggkgggggkgggkgggg",
			"fgkkkkkkkkkkkggff",
			"fgkkkkkkkggggggff",
			"ffggggggggggggfff",
		]),
		"spawn": Vector2i(2, 8),
		"walls": walls,
		"objects": {
			Vector2i(3, 8): "box", Vector2i(4, 8): "plate1", Vector2i(12, 6): "gate1",
			Vector2i(8, 4): "lever2", Vector2i(4, 3): "gate2", Vector2i(4, 1): "goal",
		},
		"wires": wires,
	}


# 用正交折线描述示范图，接线结果和手绘使用相同的位掩码。
static func _line(wires: Dictionary, channel: int, points: Array[Vector2i]) -> void:
	var here := points[0]
	for end in points:
		assert(end.x == here.x or end.y == here.y)
		var step := (end-here).sign()
		while here != end:
			wires[here] = wires.get(here,0) | channel
			here += step
		wires[end] = wires.get(end,0) | channel


static func _twin_keys() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in [5,10]:
		for y in [0,1,2,3,8,9]:
			walls.append(Vector2i(x,y))
	var wires := {}
	_line(wires,1,[Vector2i(3,4),Vector2i(3,6),Vector2i(8,6),Vector2i(8,4)])
	for x in [3,8]:
		_line(wires,2,[Vector2i(x,6),Vector2i(x+1,6),Vector2i(x+1,4),Vector2i(x+2,4)])
	return {
		"name":"双钥花圃",
		"hint":"开一个开关就能过第一扇门。第二扇门需要两个开关。",
		"rows":PackedStringArray([
			"ffgggggggggggff",
			"fgggggggggggggf",
			"ggppgggppggppgg",
			"ggppgggppggppgg",
			"gmmmmmmmmmmmmmg",
			"ggkkkDggkkDgggg",
			"ggkkkDkkkkDgggg",
			"gggggDggggDppgg",
			"fggggggggggppgf",
			"ffgggggggggggff",
		]),
		"spawn":Vector2i(1,4), "walls":walls, "wires":wires,
		"objects":{
			Vector2i(3,4):"lever1", Vector2i(8,4):"lever1",
			Vector2i(3,6):"or_g", Vector2i(8,6):"and_g",
			Vector2i(5,4):"gate2", Vector2i(10,4):"gate2", Vector2i(13,4):"goal",
		},
	}


static func _moon_locks() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in [7,12]:
		for y in [0,1,2,3,4,8,9]:
			walls.append(Vector2i(x,y))
	var wires := {}
	_line(wires,1,[Vector2i(4,5),Vector2i(2,5),Vector2i(2,3)])
	_line(wires,2,[Vector2i(2,3),Vector2i(6,3),Vector2i(6,5),Vector2i(7,5)])
	_line(wires,2,[Vector2i(9,5),Vector2i(9,7),Vector2i(11,7)])
	_line(wires,1,[Vector2i(11,7),Vector2i(11,5),Vector2i(12,5)])
	return {
		"name":"月光水闸",
		"hint":"压板让蓝门保持开启。踩两次河上的开关，重新打开金门。",
		"rows":PackedStringArray([
			"NNNNDNNNNDNNNNN",
			"NPPPDNNNNDNNPPN",
			"NPPPDNNNNDNNPPN",
			"NNkkDkkkNDNNNNN",
			"NNkkDNNkNDNNNNN",
			"NwwwmwwmwmwwmwN",
			"NNNNDNNDNDkkDNN",
			"NPPNDNNDNDkkDNN",
			"NPPNDNNNNDNNPPN",
			"NNNNDNNNNDNNNNN",
		]),
		"spawn":Vector2i(1,5), "walls":walls, "wires":wires,
		"objects":{
			Vector2i(4,5):"plate1", Vector2i(2,3):"latch_g", Vector2i(7,5):"gate2",
			Vector2i(9,5):"lever2", Vector2i(11,7):"not_b", Vector2i(12,5):"gate1", Vector2i(13,5):"goal",
		},
	}


static func _bell() -> Dictionary:
	var wires := {}
	_line(wires,1,[Vector2i(4,6),Vector2i(4,3)])
	_line(wires,2,[Vector2i(4,3),Vector2i(9,3)])
	_line(wires,1,[Vector2i(9,3),Vector2i(12,3),Vector2i(12,6)])
	return {
		"name":"三响钟楼",
		"hint":"反复踩下压板三次，再向右走两步。第四次踩下会归零。",
		"rows":PackedStringArray([
			"fffgggggggggggfff",
			"fgggppppppppggggf",
			"ggggppppppppggggg",
			"gggkkkkkkkkkDgggg",
			"gggkkggggggkDgggg",
			"gggkkggggggkDgggg",
			"gfmmmbbbbbbbmmmmg",
			"gggmmgggggggDgggg",
			"fggggpppppppDgggf",
			"fffggpppppppggfff",
		]),
		"spawn":Vector2i(2,6), "walls":[Vector2i(12,0),Vector2i(12,1),Vector2i(12,2),Vector2i(12,9)], "wires":wires,
		"objects":{
			Vector2i(4,6):"plate1", Vector2i(4,3):"count_g", Vector2i(9,3):"delay_b",
			Vector2i(12,6):"gate1", Vector2i(15,6):"goal",
		},
	}


static func _beacon() -> Dictionary:
	return {
		"name":"隔岸传信",
		"hint":"向右推箱压住踏板，看两岸的 6 档设备亮起，再绕过木箱过桥。",
		"rows":PackedStringArray([
			"ffggggDDDDgggff",
			"fggfggDDDDggfgf",
			"ggggggDDDDggggg",
			"ggggggDDDDggggg",
			"gggkkkDDDDgmmgg",
			"gmmmmkwwwwmmmmg",
			"gggkkkDDDDgmmgg",
			"ggggggDDDDggggg",
			"fggfggDDDDggfgf",
			"ffggggDDDDgggff",
		]),
		"spawn":Vector2i(2,5), "walls":[],
		"objects":{
			Vector2i(3,5):"box", Vector2i(4,5):"plate1", Vector2i(4,4):"tx_06",
			Vector2i(10,5):"gate2", Vector2i(11,5):"rx_06", Vector2i(13,5):"goal",
		},
	}


static func _bands() -> Dictionary:
	var walls: Array[Vector2i] = []
	for y in [0,1,2,3,4,5,9]:
		walls.append(Vector2i(6,y))
	for y in [0,1,2,6,7,8,9]:
		walls.append(Vector2i(12,y))
	return {
		"name":"双频回廊",
		"hint":"先踩左边的开关，再踩中间的开关。3 档和 12 档各管一扇门。",
		"rows":PackedStringArray([
			"ffgggggffffggggff",
			"fggpppgfggggggggf",
			"gggpppgggmmmggggg",
			"gggggggggmmwmwmmg",
			"gggggggggkggDgggg",
			"gggkgggggkkgDgggg",
			"gmmmmmwwwmggggggg",
			"gggkggDggggggpppg",
			"fgggggDggggggpppg",
			"ffggggggfffggggff",
		]),
		"spawn":Vector2i(1,6), "walls":walls,
		"objects":{
			Vector2i(3,6):"lever1", Vector2i(3,5):"tx_03",
			Vector2i(5,6):"rx_03", Vector2i(6,6):"gate1",
			Vector2i(9,5):"lever1", Vector2i(10,5):"tx_12",
			Vector2i(11,3):"rx_12", Vector2i(12,3):"gate1", Vector2i(15,3):"goal",
		},
	}


static func _frost_and_flame() -> Dictionary:
	var walls: Array[Vector2i] = []
	for x in [4,10]:
		for y in [0,1,2]:
			walls.append(Vector2i(x,y))
	return {
		"name":"霜火小径",
		"hint":"火豌豆烧开树篱，冰豌豆过河。右键瞄准，左键发射，Q 编队。",
		"rows":PackedStringArray([
			"ffgggDDDDgggff",
			"fgggggDDDggggf",
			"ggggggDDDggggg",
			"gccccwDDDwcccg",
			"ggggggDDDggggg",
			"fgggggDDDggggf",
			"ffggggDDDDggff",
		]),
		"spawn":Vector2i(1,3),
		"walls":walls,
		"objects":{
			Vector2i(4,3):"dry_bush",Vector2i(10,3):"bush",Vector2i(12,3):"goal",
			Vector2i(4,4):"bush",Vector2i(4,5):"bush",Vector2i(4,6):"bush",
			Vector2i(10,4):"dry_bush",Vector2i(10,5):"bush",Vector2i(10,6):"bush",
			Vector2i(0,1):"bush",Vector2i(1,1):"bush",Vector2i(2,5):"dry_bush",
			Vector2i(11,1):"dry_bush",Vector2i(12,5):"bush",Vector2i(13,5):"bush",
		},
	}
