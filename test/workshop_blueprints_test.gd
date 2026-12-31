extends "res://test/workshop_test_tree.gd"
## godot --headless --script res://test/workshop_blueprints_test.gd
const Blueprints := preload("res://scripts/plant_walk/workshop_blueprints.gd")
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const Layout := preload("res://scripts/plant_walk/workshop_layout.gd")
const Stamp := preload("res://scripts/plant_walk/workshop_stamp.gd")


# 原版图纸样本，9×2 格包含旧协议的 18 种地形。
const LEGACY_PLAN := "BLUEPRINT1.090209e99d92e79fb3e6a1a5000c1624303c4854606c7879858f9da9b5c1.a18962150f2b"
const WIRED_PLAN := "BLUEPRINT2.050106e794b5e6a1a5c60c162430c901.6886247c2d80"
const LOGIC_PLAN := "BLUEPRINT3.030201412fe15ae20de004e003f228e0.52abf3992381"
const RADIO_PLAN := "BLUEPRINT4.030301412fe15ae20de004e003f228e09ae09fe1d8e0.93861a2c193a"


func _sample(size: Vector2i) -> Dictionary:
	var cells := []
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var terrain := Store.GROUND[i % Store.GROUND.length()]
			var item := 0 if terrain == "D" else i % Store.THINGS.size()
			cells.append([Vector2i(x,y), terrain,
					item == 1, "" if item < 3 else Store.THINGS[item]])
	return {"size":size, "cells":cells}


func _compatibility(plans: Blueprints) -> void:
	var legacy := plans._decode(LEGACY_PLAN)
	assert(not legacy.is_empty() and legacy.name == "青石桥")
	assert(legacy.cells == _sample(Vector2i(9,2)).cells)
	assert(plans._encode(legacy.name, legacy) == LEGACY_PLAN)
	var source := {"size":Vector2i.ONE, "cells":[[Vector2i.ZERO, "D", false, ""]]}
	var code := plans._encode("深水", source)
	assert(not code.is_empty() and plans._decode(code).cells == source.cells)
	var deep := Store.GROUND.find("D") * Store.THINGS.size()
	for kind in range(1, Store.THINGS.size()):
		source.cells[0] = [Vector2i.ZERO, "D", kind == 1, "" if kind == 1 else Store.THINGS[kind]]
		assert(plans._encode("违规", source).is_empty())
		var body := PackedByteArray([1,1,1,65,deep+kind]).hex_encode()
		var forged := "BLUEPRINT1." + body + "." + body.sha256_text().left(12)
		assert(plans._decode(forged).is_empty())


func _signed(raw: PackedByteArray, version := "BLUEPRINT2") -> String:
	var body := raw.hex_encode()
	return version + "." + body + "." + body.sha256_text().left(12)


func _wires(plans: Blueprints) -> void:
	var mixed := _sample(Vector2i(5,1))
	mixed.cells[0] = [Vector2i.ZERO, "D", false, "", 1]
	mixed.cells[1].append(2)
	mixed.cells[3].append(3)
	mixed.cells[4].append(1)
	var scrambled := mixed.duplicate(true)
	scrambled.cells.reverse()
	var code := plans._encode("电桥", scrambled)
	assert(code == WIRED_PLAN, plans.error)
	var raw := code.split(".")[1].hex_decode()
	assert(raw[-2] == 0xc9 and raw[-1] == 1)
	var decoded := plans._decode(code)
	assert(decoded.cells == mixed.cells and decoded.cells[2].size() == 4)
	assert(plans._encode(decoded.name, decoded) == code)
	for mask in [0, -1, 4, "1", true, null, 1.0]:
		var bad := _sample(Vector2i.ONE)
		bad.cells[0].append(mask)
		assert(plans._encode("无效",bad).is_empty())
	mixed.cells[0].append(1)
	assert(plans._encode("多余",mixed).is_empty())
	assert(plans._decode(code.replace("BLUEPRINT2.", "BLUEPRINT1.")).is_empty())
	assert(plans._decode(code.replace("BLUEPRINT2.", "BLUEPRINT3.")).is_empty())
	assert(plans._decode(LEGACY_PLAN.replace("BLUEPRINT1.", "BLUEPRINT2.")).is_empty())
	var changed := raw.duplicate()
	changed[-1] |= 4
	assert(plans._decode(_signed(changed)).is_empty())
	assert(plans._decode(_signed(raw.slice(0,raw.size()-1))).is_empty())
	changed = raw.duplicate()
	changed.append(0)
	assert(plans._decode(_signed(changed)).is_empty())
	raw[-1] = 0
	raw[-2] = 0
	assert(plans._decode(_signed(raw)).is_empty())
	for size in [Vector2i(40,24), Vector2i(24,40)]:
		var full := _sample(size)
		for cell in full.cells:
			cell.append(3)
		var title := String.chr(0x20000).repeat(Blueprints.MAX_NAME_LENGTH)
		var full_code := plans._encode(title,full)
		assert(not full_code.is_empty() and full_code.length() <= Blueprints.MAX_BYTES)
		assert(plans._decode(full_code).cells == full.cells)


func _logic(plans: Blueprints) -> void:
	# 1×1 图纸可只存一个元件，不附带导线，也可附带任意合法的单色或交叉线。
	for name: String in Store.LOGIC:
		for mask in 4:
			var one := {"size":Vector2i.ONE, "cells":[[Vector2i.ZERO,"g",false,name]]}
			if mask:
				one.cells[0].append(mask)
			var code := plans._encode("门",one)
			assert(code.begins_with("BLUEPRINT3."), plans.error)
			var decoded := plans._decode(code)
			assert(decoded.cells == one.cells and plans._encode(decoded.name,decoded) == code)
			for version in ["BLUEPRINT1", "BLUEPRINT2", "BLUEPRINT4"]:
				assert(plans._decode(code.replace("BLUEPRINT3",version)).is_empty())
	for cell in [[Vector2i.ZERO,"D",false,"and_g"], [Vector2i.ZERO,"g",true,"delay_b"],
			[Vector2i.ZERO,"g",false,"not_r"], [Vector2i.ZERO,"g",false,"or_b",0]]:
		assert(plans._encode("非法",{"size":Vector2i.ONE,"cells":[cell]}).is_empty())
	# V3 即使校验值正确也须拒绝无元件、越界、错误地形、深水占用和图纸中的出生点。
	for pair in [[0,0xe0], [92,0xe0], [47,0xdf], [47,0xf2], [47,0xf3], [8,0xe0]]:
		var raw := PackedByteArray([2,1,1,65,44,0xe0,pair[0],pair[1]])
		if pair[0] == 0:
			raw[4] = 0
		assert(plans._decode(_signed(raw,"BLUEPRINT3")).is_empty())
	var mixed := plans._decode(WIRED_PLAN)
	mixed.cells[2][3] = "latch_b"
	var upgraded := plans._encode(mixed.name,mixed)
	assert(upgraded.begins_with("BLUEPRINT3.") and plans._decode(upgraded).cells == mixed.cells)
	assert(plans._decode(upgraded.left(-1)).is_empty())
	var cut := upgraded.split(".")[1].hex_decode()
	assert(plans._decode(_signed(cut.slice(0,cut.size()-1),"BLUEPRINT3")).is_empty())
	mixed.cells[2][3] = ""
	assert(plans._encode(mixed.name,mixed) == WIRED_PLAN)
	for size: Vector2i in [Vector2i(40,24), Vector2i(24,40)]:
		var full := _sample(size)
		for i in full.cells.size():
			var cell: Array = full.cells[i]
			cell[1] = Store.GROUND[floori(float(i) / 12) % 18]
			cell[2] = false
			cell[3] = Store.LOGIC[i % 12]
			cell.append(3)
		var shuffled := full.duplicate(true)
		shuffled.cells.reverse()
		var title := String.chr(0x20000).repeat(14)
		var large := plans._encode(title,shuffled)
		assert(large.length() == 3982 and large.length() <= Blueprints.MAX_BYTES)
		var loaded := plans._decode(large)
		assert(loaded.cells == full.cells and loaded.size == size)
		assert(plans._encode(loaded.name,loaded) == large)


func _radio(plans: Blueprints) -> void:
	var base := plans._decode(LOGIC_PLAN)
	assert(plans._encode(base.name,base) == LOGIC_PLAN)
	assert(plans._decode(LOGIC_PLAN.replace("BLUEPRINT3","BLUEPRINT4")).is_empty())
	var mixed := base.duplicate(true)
	mixed.size = Vector2i(3,3)
	mixed.cells.append([Vector2i(0,2),"g",false,"tx_16",2])
	mixed.cells.append([Vector2i(1,2),"N",false,"rx_01",3])
	mixed.cells.append([Vector2i(2,2),"g",false,"rx_16"])
	var code := plans._encode(mixed.name,mixed)
	assert(code.begins_with("BLUEPRINT4."), plans.error)
	var decoded := plans._decode(code)
	assert(decoded == mixed and plans._encode(decoded.name,decoded) == code)
	for version in ["BLUEPRINT1","BLUEPRINT2","BLUEPRINT3","BLUEPRINT5"]:
		assert(plans._decode(code.replace("BLUEPRINT4",version)).is_empty())
	decoded.cells.resize(6)
	decoded.size = Vector2i(3,2)
	assert(plans._encode(decoded.name,decoded) == LOGIC_PLAN)
	for key: String in Store.RADIO:
		for mask in 4:
			var one := {"size":Vector2i.ONE, "cells":[[Vector2i.ZERO,"g",false,key]]}
			if mask:
				one.cells[0].append(mask)
			var single := plans._encode("电台",one)
			assert(single.begins_with("BLUEPRINT4.") and plans._decode(single).cells == one.cells)
	for cell in [[Vector2i.ZERO,"D",false,"tx_01"], [Vector2i.ZERO,"g",true,"rx_16"],
			[Vector2i.ZERO,"g",false,"tx_00"], [Vector2i.ZERO,"g",false,"rx_1"],
			[Vector2i.ZERO,"g",false,"rx_17"], [Vector2i.ZERO,"g",false,"tx_01",4]]:
		assert(plans._encode("无效",{"size":Vector2i.ONE,"cells":[cell]}).is_empty())
	var raw := code.split(".")[1].hex_decode()
	assert(raw[-6] == 154 and raw[-4] == 159 and raw[-2] == 216)
	for pair in [[220,0xe0],[255,0xe0],[92,0xdf],[92,0xf2],[92,0xf3],[8,0xe0]]:
		var bad := raw.duplicate()
		bad[-2] = pair[0]
		bad[-1] = pair[1]
		assert(plans._decode(_signed(bad,"BLUEPRINT4")).is_empty())
	assert(plans._decode(_signed(raw.slice(0,raw.size()-1),"BLUEPRINT4")).is_empty())
	for size: Vector2i in [Vector2i(40,24), Vector2i(24,40)]:
		var full := _sample(size)
		for i in full.cells.size():
			var cell: Array = full.cells[i]
			cell[1] = Store.GROUND[floori(float(i) / 32) % 18]
			cell[2] = false
			cell[3] = Store.RADIO[i % 32]
			cell.append(3)
		var shuffled := full.duplicate(true)
		shuffled.cells.reverse()
		var title := String.chr(0x20000).repeat(14)
		var large := plans._encode(title,shuffled)
		assert(large.length() == 3982 and large.length() <= Blueprints.MAX_BYTES)
		assert(plans._decode(large).cells == full.cells)


func _bushes(plans: Blueprints) -> void:
	var base := plans._decode(RADIO_PLAN)
	assert(plans._encode(base.name,base) == RADIO_PLAN)
	assert(plans._decode(RADIO_PLAN.replace("BLUEPRINT4","BLUEPRINT5")).is_empty())
	var mixed := base.duplicate(true)
	mixed.size = Vector2i(3,4)
	mixed.cells.append([Vector2i(0,3),"g",false,"bush",3])
	mixed.cells.append([Vector2i(1,3),"N",false,"dry_bush"])
	mixed.cells.append([Vector2i(2,3),"g",false,"",1])
	var code := plans._encode(mixed.name,mixed)
	assert(code.begins_with("BLUEPRINT5.") and plans._decode(code) == mixed)
	for version in ["BLUEPRINT1","BLUEPRINT2","BLUEPRINT3","BLUEPRINT4","BLUEPRINT6"]:
		assert(plans._decode(code.replace("BLUEPRINT5",version)).is_empty())
	var raw := code.split(".")[1].hex_decode()
	assert(raw[-6] == 223 and raw[-4] == 224)
	for pair in [[228,0xe0],[255,0xe0],[220,0xdf],[224,0xf2],[224,0xf3],[8,0xe0]]:
		var bad := raw.duplicate()
		bad[-6] = pair[0]
		bad[-5] = pair[1]
		assert(plans._decode(_signed(bad,"BLUEPRINT5")).is_empty())
	for key in ["bush","dry_bush"]:
		var one := {"size":Vector2i.ONE,"cells":[[Vector2i.ZERO,"g",false,key]]}
		var single := plans._encode("灌木",one)
		assert(single.begins_with("BLUEPRINT5.") and plans._decode(single).cells == one.cells)
		one.cells[0][1] = "D"
		assert(plans._encode("深水",one).is_empty())
		one.cells[0] = [Vector2i.ZERO,"g",true,key]
		assert(plans._encode("重叠",one).is_empty())
	# 灌木旋转后跟随选区，交叉导线保留。只贴建筑时不能压住出生点或种进深水。
	var rotated := Layout.transformed(plans._decode(code),"rotate")
	assert(rotated.size == Vector2i(4,3))
	var pasted := plans._decode(plans._encode(rotated.name,rotated))
	assert(pasted.cells[0] == [Vector2i.ZERO,"g",false,"bush",3])
	assert(pasted.cells[4] == [Vector2i.DOWN,"N",false,"dry_bush"])
	var current := ["m",false,"",1]
	assert(Stamp.merge(pasted.cells[0],Stamp.Layer.ALL,current,false) == ["g",false,"bush",3])
	assert(Stamp.merge(pasted.cells[4],Stamp.Layer.BUILDINGS,current,false) == ["m",false,"dry_bush",1])
	assert(Stamp.merge(pasted.cells[4],Stamp.Layer.BUILDINGS,current,true) == current)
	assert(Stamp.merge(pasted.cells[4],Stamp.Layer.BUILDINGS,["D",false,"",0],false).is_empty())
	assert(Layout.transformed(pasted,"ccw").cells == mixed.cells)
	for size: Vector2i in [Vector2i(40,24), Vector2i(24,40)]:
		var full := _sample(size)
		for i in full.cells.size():
			var cell: Array = full.cells[i]
			cell[1] = Store.GROUND[(i >> 1) % 18]
			cell[2] = false
			cell[3] = Store.BUSHES[i % 2]
			cell.append(3)
		var title := String.chr(0x20000).repeat(14)
		var large := plans._encode(title,full)
		assert(large.length() == 3982 and plans._decode(large).cells == full.cells)


func _initialize() -> void:
	var base := OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp"
	assert(not base.is_empty() and base.is_absolute_path())
	var dir := base.path_join("workshop_blueprints_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	assert(not DirAccess.dir_exists_absolute(dir))
	var plans := Blueprints.new(dir)
	_compatibility(plans)
	_wires(plans)
	_logic(plans)
	_radio(plans)
	_bushes(plans)
	var one := _sample(Vector2i.ONE)
	for slot in [-1,0,5]:
		assert(not plans.has_slot(slot))
		assert(not plans.save_slot(slot,"边界",one))
		assert(plans.load_slot(slot).is_empty() and not plans.error.is_empty())
	for slot in range(1,5):
		var shape: Vector2i = [Vector2i.ONE,Vector2i(40,24),Vector2i(24,40),Vector2i(3,7)][slot-1]
		var plan := _sample(shape)
		var title := "花".repeat(13) + str(slot)
		assert(not plans.has_slot(slot))
		plan.cells.reverse()
		assert(plans.save_slot(slot,title,plan), plans.error)
		assert(plans.has_slot(slot))
		var loaded := Blueprints.new(dir).load_slot(slot)
		assert(loaded.name == title and loaded.size == shape)
		assert(loaded.cells == _sample(shape).cells)
		assert(plan.cells[0][0] == shape-Vector2i.ONE)
	for bad in ["","  ","超".repeat(15),"一\n二"]:
		assert(not plans.save_slot(1,bad,one))
	assert(not plans.save_slot(1,"错误",{}))
	for shape in [Vector2i(25,25),Vector2i(1,41),Vector2i(41,2),Vector2i(1,0)]:
		assert(not plans.save_slot(1,"越界",_sample(shape)))
	for bad in [[Vector2i.ZERO,"g",true,"box"],[Vector2i.ZERO,"g",false,"wall"],
			[Vector2i.ZERO,"g",false,"spawn"],[Vector2i.ZERO,"g",false,"alien"],
			[Vector2i.ZERO,"gN",false,""],[Vector2i.ZERO,"?",false,""],
			[Vector2i.LEFT,"g",false,""],[Vector2i.ZERO,"g",1,""],
			[Vector2i.ZERO,"g",false],null]:
		assert(not plans.save_slot(1,"违规",{"size":Vector2i.ONE,"cells":[bad]}))
	var pair := _sample(Vector2i(2,1))
	pair.cells[1][0] = Vector2i.ZERO
	assert(not plans.save_slot(1,"重复",pair))
	pair.cells.pop_back()
	assert(not plans.save_slot(1,"遗漏",pair))
	assert(plans.load_slot(1).name == "花".repeat(13)+"1")
	# 校验码正确但含有出生点、越界编号或错误尺寸也必须拒绝。
	for bytes in [PackedByteArray([1,1,1,65,2]),PackedByteArray([1,1,1,65,255]),PackedByteArray([1,2,1,65,0])]:
		var body: String = bytes.hex_encode()
		assert(plans._decode("%s.%s.%s" % [Blueprints.VERSION,body,body.sha256_text().left(12)]).is_empty())
	assert(plans.save_slot(1,"上一版",one))
	assert(plans.save_slot(1,"当前版",one))
	assert(plans.save_slot(1,"当前版",one))
	assert(plans.load_slot(1).name == "当前版" and not plans.recovered)
	var file := FileAccess.open(plans._path(1),FileAccess.WRITE)
	file.store_string("X".repeat(Blueprints.MAX_BYTES+1))
	file.close()
	assert(plans.load_slot(1).name == "上一版" and plans.recovered)
	assert(plans.save_slot(1,"恢复后",one), plans.error)
	assert(plans.load_slot(1).name == "恢复后" and not plans.recovered)
	file = FileAccess.open(plans._path(2),FileAccess.WRITE)
	file.store_string("damaged")
	file.close()
	assert(plans.load_slot(2).is_empty() and not plans.error.is_empty())
	assert(plans.load_slot(3).size == Vector2i(24,40) and plans.error.is_empty())
	# 旧图纸被带线图纸替换后再损坏，仍能回退到原版本。
	var old := plans.load_slot(4)
	var newer := old.duplicate(true)
	newer.cells[0].append(3)
	assert(plans.save_slot(4,"交叉",newer), plans.error)
	assert(plans.load_slot(4).cells == newer.cells)
	file = FileAccess.open(plans._path(4), FileAccess.WRITE)
	file.store_string("BLUEPRINT2.bad")
	file.close()
	var backup := plans.load_slot(4)
	assert(plans.recovered and backup.cells == old.cells and backup.name == old.name)
	# 替换旧图纸后损坏，确保还可以读取 V2 的导线和深水。
	var wired := plans._decode(WIRED_PLAN)
	assert(plans.save_slot(3,wired.name,wired))
	var logic := wired.duplicate(true)
	logic.cells[2][3] = "delay_b"
	assert(plans.save_slot(3,"计时器",logic))
	assert(plans.load_slot(3).cells == logic.cells)
	file = FileAccess.open(plans._path(3),FileAccess.WRITE)
	file.store_string("BLUEPRINT3.bad")
	file.close()
	backup = plans.load_slot(3)
	assert(plans.recovered and plans._encode(backup.name,backup) == WIRED_PLAN)
	# 无线设备写入后，坏档仍能回退到原来的逻辑图纸。
	var previous := plans._decode(LOGIC_PLAN)
	assert(plans.save_slot(2,previous.name,previous))
	var radio := previous.duplicate(true)
	radio.cells[0][3] = "tx_16"
	radio.cells[1][3] = "rx_16"
	assert(plans.save_slot(2,"十六档",radio))
	assert(plans.load_slot(2).cells == radio.cells)
	file = FileAccess.open(plans._path(2),FileAccess.WRITE)
	file.store_string("BLUEPRINT4.bad")
	file.close()
	backup = plans.load_slot(2)
	assert(plans.recovered and plans._encode(backup.name,backup) == LOGIC_PLAN)
	var shrubs := plans._decode(RADIO_PLAN)
	assert(plans.save_slot(1,shrubs.name,shrubs))
	shrubs.cells[0][3] = "bush"
	shrubs.cells[1][3] = "dry_bush"
	assert(plans.save_slot(1,"灌木林",shrubs))
	assert(plans.load_slot(1).cells == shrubs.cells)
	file = FileAccess.open(plans._path(1),FileAccess.WRITE)
	file.store_string("BLUEPRINT5.bad")
	file.close()
	backup = plans.load_slot(1)
	assert(plans.recovered and plans._encode(backup.name,backup) == RADIO_PLAN)
	for slot in range(1,5):
		for ext in ["",".bak",".tmp"]:
			var path := plans._path(slot) + str(ext)
			assert(path.get_base_dir() == dir)
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(dir)
	print("WORKSHOP_BLUEPRINTS_OK")
	quit()
