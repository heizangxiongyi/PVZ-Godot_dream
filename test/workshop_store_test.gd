extends "res://test/workshop_test_tree.gd"
## godot --headless --script res://test/workshop_store_test.gd
const Store := preload("res://scripts/plant_walk/workshop_store.gd")


# 固定的旧版样本覆盖 18 种地形、墙体、出生点和所有机关。不要用当前编号重新生成。
const LEGACY_CODE := "GARDEN1.CQUWGADlpJzpl7TCt+awtOS4iuiKseWbrSAx55So566x5a2Q5Y6L5L2P5py65YWz44CCAQIBCwEWASEBLAE3AUIBTQFYAWYBcgF+AYoBlgGiAa4BugG7BwABAQkAAQEJAA==.6c8009f4bcbd"
const WIRED_CODE := "GARDEN2.CQUWGADlpJzpl7TCt+awtOS4iuiKseWbrSAx55So566x5a2Q5Y6L5L2P5py65YWz44CCAQIBCwEWASEBLAE3AUIBTQFYAWYBcgF+AYoBlgGiAa4BugG7BwABAQkAAQEIAAHGOQCAAAAABAAAAAAD.65217aeefb9f"
const LOGIC_CODE := "GARDEN3.BwUBAABBCOAv4VriDeAE4APyKOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4A==.870b424d4a43"
const RADIO_CODE := "GARDEN4.BwUBAABBCOAv4VriDeAE4APyKOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgAOAA4ADgXeDb4A==.8da62a747390"


func _deep_water(store: Store, data: Dictionary) -> void:
	var wet := data.duplicate(true)
	wet.rows[4] = "DDggggggD"
	var water := Vector2i(0, 4)
	var code := store.encode(wet)
	assert(not code.is_empty(), store.error)
	assert(store.encode(wet.merged({"bridges":{water:true}})) == code)
	assert(store.save_slot(1, wet), store.error)
	var loaded := store.load_slot(1)
	assert(loaded.rows == wet.rows and not loaded.has("bridges"))
	assert(store.encode(loaded) == code)
	for invalid in [{"spawn":water}, {"walls":[water]}, {"objects":{water:"box"}}]:
		assert(not store.save_slot(1, wet.merged(invalid, true)) and store.error.contains("深水"))
	assert(store.encode(store.load_slot(1)) == code)
	# 仅修改内容并重新计算校验码，验证导入也会检查格子占用。
	var deep := Store.GROUND.find("D") * Store.THINGS.size()
	for kind in range(1, Store.THINGS.size()):
		var bytes := PackedByteArray([7,5,1,0,0,65,1,deep+kind,1,0 if kind == 2 else 2,33,0])
		var payload := Marshalls.raw_to_base64(bytes)
		var forged := "GARDEN1." + payload + "." + payload.sha256_text().left(12)
		assert(store.decode(forged).is_empty() and store.error.contains("深水"))


func _signed(bytes: PackedByteArray, version := "GARDEN2") -> String:
	var body := Marshalls.raw_to_base64(bytes)
	return version + "." + body + "." + body.sha256_text().left(12)


func _wires(store: Store, data: Dictionary) -> void:
	assert(not store.decode(LEGACY_CODE).has("wires"))
	assert(store.encode(data.merged({"wires":{}})) == LEGACY_CODE)
	# 9×5 共 45 格，跨行打包，最后一个字节只有最低两位有效。
	var wired := data.duplicate(true)
	wired.rows[4] = "ggggggggD"
	wired["wires"] = {Vector2i(0,0):1, Vector2i(1,0):2, Vector2i(2,0):3,
			Vector2i(2,1):2, Vector2i(7,2):1, Vector2i(8,4):3}
	var code := store.encode(wired)
	assert(code == WIRED_CODE, store.error)
	var raw := Marshalls.base64_to_raw(code.split(".")[1])
	assert(raw[-12] == 0x39 and raw[-1] == 3)
	var decoded := store.decode(code)
	assert(decoded.wires == wired.wires and decoded.objects == data.objects)
	assert(store.encode(decoded) == code)
	assert(store.decode(code.replace("GARDEN2.", "GARDEN1.")).is_empty())
	assert(store.decode(code.replace("GARDEN2.", "GARDEN3.")).is_empty())
	assert(store.decode(LEGACY_CODE.replace("GARDEN1.", "GARDEN2.")).is_empty())
	for invalid in [null, [], {Vector2i(9,0):1}, {Vector2i(0,5):3}, {Vector2i.LEFT:2},
			{Vector2.ZERO:1}, {"0,0":1}, {Vector2i.ZERO:0}, {Vector2i.ZERO:4},
			{Vector2i.ZERO:-1}, {Vector2i.ZERO:1.0}, {Vector2i.ZERO:true}, {Vector2i.ZERO:"3"}]:
		assert(store.encode(data.merged({"wires":invalid})).is_empty())
	var changed := raw.duplicate()
	changed[-1] |= 4
	assert(store.decode(_signed(changed)).is_empty())
	assert(store.decode(_signed(raw.slice(0,raw.size()-1))).is_empty())
	changed = raw.duplicate()
	changed.append(0)
	assert(store.decode(_signed(changed)).is_empty())
	for i in range(raw.size()-12,raw.size()):
		raw[i] = 0
	assert(store.decode(_signed(raw)).is_empty())
	# 最长 UTF-8 字段、每格不同的连续地形、满图交叉。
	var largest := data.duplicate(true)
	largest.name = String.chr(0x20000).repeat(Store.MAX_NAME_LENGTH)
	largest.hint = String.chr(0x20000).repeat(Store.MAX_HINT_LENGTH)
	largest.rows.clear()
	largest["wires"] = {}
	for y in 24:
		largest.rows.append("gN".repeat(20))
		for x in 40:
			largest.wires[Vector2i(x,y)] = 3
	var full_code := store.encode(largest)
	assert(not full_code.is_empty() and full_code.length() <= Store.MAX_CODE_LENGTH)
	var full := store.decode(full_code)
	assert(full.wires == largest.wires and full.rows == largest.rows)
	assert(store.encode(full) == full_code)
	# 旧存档升级和损坏回退，不覆盖上一次有效的无线地图。
	assert(store.save_slot(2,data))
	assert(store.save_slot(2,wired))
	assert(store.encode(store.load_slot(2)) == code)
	assert(not store.save_slot(2, data.merged({"wires":{Vector2i.ZERO:0}})))
	assert(store.encode(store.load_slot(2)) == code)
	var file := FileAccess.open(store._path(2),FileAccess.WRITE)
	file.store_string(_signed(raw))
	file.close()
	var backup := store.load_slot(2)
	assert(store.recovered and store.encode(backup) == LEGACY_CODE)


func _logic(store: Store, data: Dictionary) -> void:
	# 不接线、只接入一色和两色都可存档。删掉最后一个元件就退回旧格式。
	var mixed := data.duplicate(true)
	var pos := Vector2i(8,4)
	mixed.objects[pos] = "and_g"
	var code := ""
	for mask in 4:
		mixed["wires"] = {pos:mask} if mask else {}
		code = store.encode(mixed)
		assert(code.begins_with("GARDEN3."), store.error)
		var decoded := store.decode(code)
		assert(decoded.objects == mixed.objects and decoded.walls == mixed.walls)
		assert(decoded.get("wires", {}) == mixed.wires and decoded.has("wires") == (mask != 0))
		assert(store.encode(decoded) == code)
	var back := store.decode(code)
	back.objects.erase(pos)
	assert(store.encode(back).begins_with("GARDEN2."))
	back.wires.clear()
	assert(store.encode(back) == LEGACY_CODE)
	for old in ["GARDEN1", "GARDEN2", "GARDEN4"]:
		assert(store.decode(code.replace("GARDEN3",old)).is_empty())
	assert(store.decode(code.left(-1)).is_empty())
	var raw := Marshalls.base64_to_raw(code.split(".")[1])
	assert(raw[-2] == (11 << 2 | 3) and raw[-1] == 0xe0)
	assert(store.decode(_signed(raw.slice(0,raw.size()-2),"GARDEN3")).is_empty())
	# 重算校验值，确保版本、物件、地形、出生点和深水占用仍被严格检查。
	for pair in [[0,0xe0], [8,0xe0], [92,0xe0], [47,0xdf], [47,0xf2], [47,0xf3]]:
		var bad := raw.duplicate()
		bad[-2] = pair[0]
		bad[-1] = pair[1]
		assert(store.decode(_signed(bad,"GARDEN3")).is_empty())
	for invalid in [{pos:"and_r"}, {data.spawn:"not_g"}, {data.walls[0]:"latch_b"}]:
		assert(store.encode(data.merged({"objects":invalid},true)).is_empty())
	var wet := mixed.duplicate(true)
	wet.rows[4] = "ggggggggD"
	assert(store.encode(wet).is_empty() and store.error.contains("深水"))
	# 每个元件轮流放在所有可用地形，交叉线铺满最大地图。
	var names := ["and_g", "or_g", "not_g", "delay_g", "count_g", "latch_g",
			"and_b", "or_b", "not_b", "delay_b", "count_b", "latch_b"]
	assert(Store.LOGIC == names)
	var full := {"name":String.chr(0x20000).repeat(20), "hint":String.chr(0x20000).repeat(160),
			"rows":PackedStringArray(), "spawn":Vector2i.ZERO, "walls":[], "objects":{}, "wires":{}}
	for y in 24:
		var row := ""
		for x in 40:
			var i := y * 40 + x
			row += Store.GROUND[floori(float(i) / 12) % 18]
			full.wires[Vector2i(x,y)] = 3
			if i > 0:
				full.objects[Vector2i(x,y)] = names[i % 12]
		full.rows.append(row)
	var large := store.encode(full)
	assert(large.length() == 3549 and large.length() <= Store.MAX_CODE_LENGTH)
	var loaded := store.decode(large)
	assert(loaded.objects == full.objects and loaded.rows == full.rows and loaded.wires == full.wires)
	assert(store.encode(loaded) == large)
	# 错误的新档仍可回退到之前的 V2 存档。
	assert(store.save_slot(3,store.decode(WIRED_CODE)))
	assert(store.save_slot(3,full))
	assert(store.encode(store.load_slot(3)) == large)
	var file := FileAccess.open(store._path(3),FileAccess.WRITE)
	file.store_string(large.left(-1))
	file.close()
	var backup := store.load_slot(3)
	assert(store.recovered and store.encode(backup) == WIRED_CODE)


func _radio(store: Store) -> void:
	# 固定 V3 样本含两个逻辑元件、箱子、墙、深水、终点和三种导线。
	var base := store.decode(LOGIC_CODE)
	assert(store.encode(base) == LOGIC_CODE and base.objects[Vector2i(2,0)] == "latch_b")
	assert(store.decode(LOGIC_CODE.replace("GARDEN3","GARDEN4")).is_empty())
	var tx := Vector2i(5,4)
	var rx := Vector2i(6,4)
	var mixed := base.duplicate(true)
	mixed.objects[tx] = "tx_01"
	mixed.objects[rx] = "rx_16"
	mixed.wires[tx] = 1
	mixed.wires[rx] = 3
	var code := store.encode(mixed)
	assert(code.begins_with("GARDEN4."), store.error)
	var decoded := store.decode(code)
	assert(decoded == mixed and store.encode(decoded) == code)
	for version in ["GARDEN1","GARDEN2","GARDEN3","GARDEN5"]:
		assert(store.decode(code.replace("GARDEN4",version)).is_empty())
	for pos: Vector2i in [tx,rx]:
		decoded.objects.erase(pos)
		decoded.wires.erase(pos)
	assert(store.encode(decoded) == LOGIC_CODE)
	# 只靠一个无线设备也必须升级，导线并非必填。
	var solo := {"name":"收发", "rows":base.rows, "spawn":base.spawn, "walls":[], "objects":{}}
	assert(Store.RADIO.size() == 32)
	for i in 32:
		var key := ("tx_" if i < 16 else "rx_") + ("%02d" % (1 + i % 16))
		assert(Store.RADIO[i] == key)
		solo.objects[tx] = key
		var isolated := store.encode(solo)
		assert(isolated.begins_with("GARDEN4."))
		var loaded := store.decode(isolated)
		assert(loaded.objects == solo.objects and not loaded.has("wires"))
	for key in ["tx_00","tx_1","tx_001","tx_17","rx_00","rx_1","rx_17","rx_99","TX_01"]:
		solo.objects[tx] = key
		assert(store.encode(solo).is_empty())
	for pos: Vector2i in [Vector2i(5,0),base.spawn,base.walls[0]]:
		var bad := base.duplicate(true)
		bad.objects[pos] = "tx_16"
		assert(store.encode(bad).is_empty())
	var raw := Marshalls.base64_to_raw(code.split(".")[1])
	assert(raw[-4] == 93 and raw[-2] == 219)
	for pair in [[220,0xe0],[255,0xe0],[219,0xdf],[219,0xf2],[219,0xf3]]:
		var bad := raw.duplicate()
		bad[-2] = pair[0]
		bad[-1] = pair[1]
		assert(store.decode(_signed(bad,"GARDEN4")).is_empty())
	assert(store.decode(_signed(raw.slice(0,raw.size()-2),"GARDEN4")).is_empty())
	# 最大尺寸和最长文本。32 种设备轮流经过全部 18 种可放置地形。
	var full := {"name":String.chr(0x20000).repeat(20), "hint":String.chr(0x20000).repeat(160),
			"rows":PackedStringArray(), "spawn":Vector2i.ZERO, "walls":[], "objects":{}, "wires":{}}
	for y in 24:
		var row := ""
		for x in 40:
			var i := y * 40 + x
			row += Store.GROUND[floori(float(i) / 32) % 18]
			full.wires[Vector2i(x,y)] = 3
			if i:
				full.objects[Vector2i(x,y)] = Store.RADIO[i % 32]
		full.rows.append(row)
	var large := store.encode(full)
	assert(large.length() == 3549 and large.length() <= Store.MAX_CODE_LENGTH)
	assert(store.encode(store.decode(large)) == large)
	assert(store.save_slot(4,base) and store.save_slot(4,full))
	assert(store.encode(store.load_slot(4)) == large)
	var file := FileAccess.open(store._path(4),FileAccess.WRITE)
	file.store_string(large.left(-1))
	file.close()
	var backup := store.load_slot(4)
	assert(store.recovered and store.encode(backup) == LOGIC_CODE)


func _bushes(store: Store) -> void:
	var base := store.decode(RADIO_CODE)
	assert(store.encode(base) == RADIO_CODE and base.objects[Vector2i(6,4)] == "rx_16")
	assert(store.decode(RADIO_CODE.replace("GARDEN4","GARDEN5")).is_empty())
	var mixed := base.duplicate(true)
	var green := Vector2i(3,4)
	var dry := Vector2i(4,4)
	mixed.objects[green] = "bush"
	mixed.objects[dry] = "dry_bush"
	mixed.wires[green] = 3
	mixed.wires[dry] = 2
	var code := store.encode(mixed)
	assert(code.begins_with("GARDEN5.") and store.decode(code) == mixed)
	assert(store.encode(mixed.merged({"burnt":{dry:true},"party":["a","b","c","d"]})) == code)
	for version in ["GARDEN1","GARDEN2","GARDEN3","GARDEN4","GARDEN6"]:
		assert(store.decode(code.replace("GARDEN5",version)).is_empty())
	var raw := Marshalls.base64_to_raw(code.split(".")[1])
	assert(raw[-8] == 223 and raw[-6] == 226)
	for pair in [[228,0xe0],[255,0xe0],[220,0xdf],[224,0xf2],[224,0xf3]]:
		var bad := raw.duplicate()
		bad[-8] = pair[0]
		bad[-7] = pair[1]
		assert(store.decode(_signed(bad,"GARDEN5")).is_empty())
	for kind in ["bush","dry_bush"]:
		var solo := {"name":"试种","rows":base.rows,"spawn":base.spawn,"walls":[],"objects":{green:kind}}
		var single := store.encode(solo)
		assert(single.begins_with("GARDEN5.") and store.decode(single).objects == solo.objects)
		for pos: Vector2i in [Vector2i(5,0),base.spawn,base.walls[0]]:
			var bad := base.duplicate(true)
			bad.objects[pos] = kind
			assert(store.encode(bad).is_empty())
	var full := {"name":String.chr(0x20000).repeat(20), "hint":String.chr(0x20000).repeat(160),
			"rows":PackedStringArray(), "spawn":Vector2i.ZERO, "walls":[], "objects":{}, "wires":{}}
	for y in 24:
		var row := ""
		for x in 40:
			var i := y * 40 + x
			row += Store.GROUND[(i >> 1) % 18]
			full.wires[Vector2i(x,y)] = 3
			if i:
				full.objects[Vector2i(x,y)] = Store.BUSHES[i % 2]
		full.rows.append(row)
	var large := store.encode(full)
	assert(large.length() == 3549 and store.encode(store.decode(large)) == large)
	assert(store.save_slot(5,base) and store.save_slot(5,full))
	assert(store.encode(store.load_slot(5)) == large)
	var file := FileAccess.open(store._path(5),FileAccess.WRITE)
	file.store_string(large.left(-1))
	file.close()
	var backup := store.load_slot(5)
	assert(store.recovered and store.encode(backup) == RADIO_CODE)


func _party(store: Store, folder: String) -> void:
	var path := folder.path_join(Store.PARTY_FILE)
	var defaults: Array[String] = ["pea","sun","ice","叶"]
	var allowed := ["sun","pea","叶","ice","fire"]
	var party := ["叶","sun","fire","ice"]
	var fresh := store.load_party(allowed,defaults)
	assert(fresh == defaults and store.error.is_empty() and not FileAccess.file_exists(path))
	fresh.reverse()
	assert(fresh != defaults and store.load_party(allowed,defaults) == defaults)
	assert(store.save_party(party,allowed) and store.save_party(party,allowed))
	var newer := Store.new(folder)
	var original := FileAccess.get_file_as_string(path)
	assert(original.begins_with("PARTY1\n叶\nsun\nfire\nice\n"))
	assert(newer.load_party(allowed,defaults) == party)
	# 上次队伍中有已移除的角色时只回退显示，不改写原配置。
	assert(newer.load_party(defaults,defaults) == defaults)
	assert(newer.load_party(allowed,defaults) == party)
	for bad in [[], ["sun","pea","ice"], allowed, ["sun","pea","ice","ice"],
			["sun","pea","ice","missing"], ["sun","pea","ice",1], ["sun","pea","ice",null]]:
		assert(not newer.save_party(bad,allowed) and not newer.error.is_empty())
	for invalid in [""," ","a\nb","a\rb","x".repeat(Store.MAX_PARTY_ID+1)]:
		assert(not newer.save_party(["sun","pea","ice",invalid],allowed+[invalid]))
	assert(FileAccess.get_file_as_string(path) == original and not FileAccess.file_exists(path+".tmp"))
	assert(newer.save_party(defaults,allowed) and store.load_party(allowed,defaults) == defaults)
	var duplicate := "PARTY1\nsun\nsun\nice\nfire"
	for bad_text in ["", original.replace("fire","pea"), original+"\n", "x".repeat(Store.MAX_PARTY_BYTES+1),
			duplicate+"\n"+duplicate.sha256_text().left(12)]:
		var file := FileAccess.open(path,FileAccess.WRITE)
		file.store_string(bad_text)
		file.close()
		assert(store.load_party(allowed,defaults) == defaults and not store.error.is_empty())
	assert(store.load_party(["sun","sun","pea","叶","ice"],[]) == ["sun","pea","叶","ice"])
	assert(store.load_party(["pea","ice"],defaults).is_empty())
	assert(store.save_party(party,allowed) and newer.load_party(allowed,defaults) == party)
	# 存档与队伍相互独立，导入作品不能改变队伍，分享码也不带当前阵容。
	var data := store.decode(RADIO_CODE)
	data["party"] = defaults
	assert(store.encode(data) == RADIO_CODE and not store.decode(RADIO_CODE).has("party"))
	assert(store.load_party(allowed,defaults) == party and not store.has_slot(0))
	DirAccess.remove_absolute(path)


func _initialize() -> void:
	var root_dir := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(not root_dir.is_empty() and root_dir.is_absolute_path())
	var isolated := root_dir.path_join("workshop_test_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(isolated))
	var store := Store.new(isolated)
	var data := {
		"name": "夜间·水上花园 1", "hint": "用箱子压住机关。",
		"rows": PackedStringArray(["gNdrRpPma", "cwbsiuklf", "ggggggggg", "ggggggggg", "ggggggggg"]),
		"spawn": Vector2i(0, 0),
		"walls": [Vector2i(7, 2), Vector2i(8, 3)],
		"objects": {}
	}
	for i in 8:
		data.objects[Vector2i(i, 1)] = Store.THINGS[i+3]
	var legacy := store.decode(LEGACY_CODE)
	assert(not legacy.is_empty() and legacy.rows == data.rows and legacy.objects == data.objects)
	assert(store.encode(legacy) == LEGACY_CODE)
	_party(store, isolated)
	_deep_water(store, data)
	_wires(store, data)
	_logic(store, data)
	_radio(store)
	_bushes(store)
	var code := store.encode(data)
	assert(code == LEGACY_CODE)
	assert(not code.is_empty(), store.error)
	var restored := store.decode(code)
	assert(not restored.is_empty(), store.error)
	assert(restored.rows == data.rows and restored.walls == data.walls and restored.spawn == data.spawn)
	assert(restored.objects == data.objects and restored.hint == data.hint and restored.name == data.name)
	assert(store.encode(restored) == code)
	for bad in ["", "GARDEN2.aa.bb", code.left(-1), code.repeat(100), "GARDEN1.!!!!.0123456789ab"]:
		assert(store.decode(bad).is_empty() and not store.error.is_empty())
	for bad in [PackedByteArray([7,5,1,0,0,65,1,2,34,2]), PackedByteArray([7,5,1,0,0,65,255,0]),
			PackedByteArray([7,5,1,0,0,65,35,255]), PackedByteArray([7,5,1,0,0,65,35,0])]:
		var payload := Marshalls.raw_to_base64(bad)
		assert(store.decode("GARDEN1." + payload + "." + payload.sha256_text().left(12)).is_empty())
	for invalid in [{"spawn":data.walls[0]}, {"spawn": Vector2i(-1, 0)}, {"walls":[Vector2i(9,4)]},
			{"name":" "}, {"name":"a".repeat(21)}, {"rows": PackedStringArray(["gg"])},
			{"objects": {Vector2i.ZERO:"box"}}, {"objects": {Vector2i(1,1):"unknown"}}]:
		assert(store.encode(data.merged(invalid, true)).is_empty() and not store.error.is_empty())
	var max_map := data.duplicate(true)
	max_map.name = "园".repeat(20)
	max_map.hint = "花".repeat(Store.MAX_HINT_LENGTH)
	max_map.rows.clear()
	for i in 24:
		max_map.rows.append("gN".repeat(20))
	assert(store.decode(store.encode(max_map)).rows == max_map.rows)
	for i in 24:
		max_map.rows[i] = "g".repeat(40)
	assert(store.decode(store.encode(max_map)).rows == max_map.rows)
	# 隔离测试目录，不修改玩家的草稿和存档。
	assert(not store.has_slot(0) and not store.has_slot(7))
	assert(not store.save_slot(-1,data) and not store.save_slot(7,data))
	assert(store.save_slot(0,data) and store.has_slot(0), store.error)
	assert(store.save_slot(6,data) and store.has_slot(6), store.error)
	data.name = "第二次保存"
	assert(store.save_slot(6,data), store.error)
	assert(store.save_slot(6,data), store.error)
	var newer := Store.new(isolated)
	assert(newer.load_slot(0).name == restored.name)
	assert(newer.load_slot(6).name == data.name and not newer.recovered)
	var file := FileAccess.open(store._path(6),FileAccess.WRITE)
	file.store_string("damaged")
	file.close()
	assert(newer.load_slot(6).name == restored.name and newer.recovered)
	assert(newer.save_slot(6,data), newer.error)
	assert(newer.load_slot(6).name == data.name and not newer.recovered)
	data.name = "最新地图"
	assert(newer.save_slot(6,data), newer.error)
	assert(newer.load_slot(6).name == data.name)
	for slot in [0,1,2,3,4,5,6]:
		for ext in ["",".bak",".tmp"]:
			var path: String = store._path(slot)+ext
			assert(path.get_base_dir() == isolated)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(isolated)
	print("WORKSHOP_STORE_OK")
	quit()
