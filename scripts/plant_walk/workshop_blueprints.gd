extends RefCounted
## 只持久化矩形选区的地形、墙体、机关与导线。图纸和地图存档使用不同的文件与版本号。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const VERSION := "BLUEPRINT1"
const WIRE_VERSION := "BLUEPRINT2"
const LOGIC_VERSION := "BLUEPRINT3"
const RADIO_VERSION := "BLUEPRINT4"
const BUSH_VERSION := "BLUEPRINT5"
const VERSIONS := [VERSION, WIRE_VERSION, LOGIC_VERSION, RADIO_VERSION, BUSH_VERSION]
const MAX_NAME_LENGTH := 14
# V1/V2 最长 2542 字节，V3 至 V5 每格固定两字节，含标题和校验字段最长 3982 字节。
const LEGACY_MAX_BYTES := 2560
const MAX_BYTES := 4096
const SLOT_COUNT := 4
var error := ""
var recovered := false
var _folder: String


func _init(directory: String) -> void:
	_folder = directory


func _path(slot: int) -> String:
	return _folder.path_join("blueprint_%d.txt" % slot)


func has_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		return false
	var path := _path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


static func _size_ok(size: Vector2i) -> bool:
	return mini(size.x, size.y) >= 1 and mini(size.x, size.y) <= 24 and maxi(size.x, size.y) <= 40


static func _title_ok(title: String) -> bool:
	if title.length() > MAX_NAME_LENGTH or title.strip_edges().is_empty():
		return false
	for i in title.length():
		if title.unicode_at(i) < 32:
			return false
	return true


func _encode(title: String, source: Dictionary) -> String:
	if not _title_ok(title):
		error = "图纸名需要 1 至 14 个字符，请使用单行文字"
		return ""
	error = "请选择完整的矩形图纸，最大为 40 × 24 格或 24 × 40 格"
	if not source.get("size") is Vector2i or not source.get("cells") is Array:
		return ""
	var size: Vector2i = source.size
	if not _size_ok(size) or source.cells.size() != size.x * size.y:
		return ""
	# 旋转、翻转后的选区可能没有按行排列，按相对坐标放回固定位置。
	var tiles: Array[Vector3i] = []
	tiles.resize(size.x * size.y)
	tiles.fill(Vector3i(-1, -1, -1))
	var kinds := Store.object_kinds()
	var max_kind := 0
	var wires := {}
	error = "图纸包含重复坐标、无效地形或重叠的墙和机关"
	for item in source.cells:
		if not item is Array or item.size() not in [4, 5] or not item[0] is Vector2i:
			return ""
		var pos: Vector2i = item[0]
		if not Rect2i(Vector2i.ZERO, size).has_point(pos):
			return ""
		var index := pos.y * size.x + pos.x
		if tiles[index].x >= 0 or not item[1] is String or item[1].length() != 1:
			return ""
		if not item[2] is bool or not item[3] is String:
			return ""
		var terrain := Store.GROUND.find(item[1])
		var kind := kinds.find(item[3])
		if terrain < 0 or (kind != 0 and (kind < 3 or item[2])):
			return ""
		if not Store.can_place(item[1], item[2] or kind != 0):
			error = "图纸中的深水格不能放置墙体或机关"
			return ""
		if item.size() == 5:
			if not Store.valid_mask(item[4]):
				error = "图纸中的线路类型无效"
				return ""
			wires[pos] = item[4]
		max_kind = maxi(max_kind, kind)
		tiles[index] = Vector3i(terrain, 1 if item[2] else kind, wires.get(pos, 0))
	var name_bytes := title.to_utf8_buffer()
	var bytes := PackedByteArray([size.x, size.y, name_bytes.size()])
	bytes.append_array(name_bytes)
	var format_id := Store.format_for(max_kind, not wires.is_empty())
	if format_id >= Store.Format.MODULES:
		for tile in tiles:
			Store.append_extended_tile(bytes, tile.x, tile.y, tile.z)
	else:
		for tile in tiles:
			bytes.append(tile.x * Store.THINGS.size() + tile.y)
		if format_id == Store.Format.WIRED:
			bytes.append_array(Store.pack_wires(wires, size))
	var body := bytes.hex_encode()
	error = ""
	return "%s.%s.%s" % [VERSIONS[format_id], body, body.sha256_text().left(12)]


func _decode(code: String) -> Dictionary:
	if code.length() > MAX_BYTES:
		return {}
	var parts := code.split(".")
	var format_id := VERSIONS.find(parts[0]) if parts.size() == 3 else -1
	if format_id < 0:
		return {}
	var extended := format_id >= Store.Format.MODULES
	if not extended and code.length() > LEGACY_MAX_BYTES:
		return {}
	var body := parts[1]
	if body.length() < 10 or body.length() % 2 != 0 or parts[2] != body.sha256_text().left(12):
		return {}
	for ch in body:
		if not "0123456789abcdef".contains(ch):
			return {}
	var bytes := body.hex_decode()
	var size := Vector2i(bytes[0], bytes[1])
	var start := 3 + bytes[2]
	var stride := 2 if extended else 1
	var end := start + size.x * size.y * stride
	if not _size_ok(size) or end > bytes.size():
		return {}
	var wires := {}
	if format_id == Store.Format.WIRED:
		wires = Store.unpack_wires(bytes.slice(end), size)
		if wires.is_empty():
			return {}
	elif bytes.size() != end:
		return {}
	var name_bytes := bytes.slice(3, start)
	var title := name_bytes.get_string_from_utf8()
	if not _title_ok(title) or title.to_utf8_buffer() != name_bytes:
		return {}
	var cells := []
	var kinds := Store.object_kinds()
	var max_kind := 0
	for y in size.y:
		for x in size.x:
			var tile := Store.read_tile(bytes, start + (y * size.x + x) * stride, format_id)
			var kind := tile.y
			if tile.x < 0 or kind == 2:
				return {}
			max_kind = maxi(max_kind, kind)
			var terrain := Store.GROUND[tile.x]
			if not Store.can_place(terrain, kind != 0):
				return {}
			var pos := Vector2i(x, y)
			var cell := [pos, terrain, kind == 1, "" if kind == 1 else kinds[kind]]
			var mask: int = tile.z if extended else wires.get(pos, 0)
			if mask:
				cell.append(mask)
			cells.append(cell)
	if Store.format_for(max_kind, not wires.is_empty()) != format_id:
		return {}
	return {"name":title, "size":size, "cells":cells}


func _read(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var length := file.get_length()
	if length > MAX_BYTES:
		file.close()
		return ""
	var raw := file.get_buffer(length)
	file.close()
	var text := raw.get_string_from_ascii()
	return text if text.length() == length else ""


func load_slot(slot: int) -> Dictionary:
	error = ""
	recovered = false
	if not has_slot(slot):
		error = "图纸槽为空或不存在"
		return {}
	var path := _path(slot)
	var data := _decode(_read(path))
	if data.is_empty():
		data = _decode(_read(path + ".bak"))
		recovered = not data.is_empty()
	if data.is_empty():
		error = "图纸损坏，未找到有效备份"
	return data


func save_slot(slot: int, title: String, source: Dictionary) -> bool:
	recovered = false
	if slot < 1 or slot > SLOT_COUNT:
		error = "无效的图纸槽"
		return false
	var code := _encode(title, source)
	if code.is_empty():
		return false
	var path := _path(slot)
	var old := _read(path)
	if old == code:
		return true
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		error = "无法创建图纸目录"
		return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		error = "无法写入图纸"
		return false
	file.store_string(code)
	file.close()
	if _read(temp) != code:
		error = "图纸未能写入完整，请检查磁盘空间"
		return false
	# 临时文件复读成功才轮转。坏档不得挤掉可恢复的旧版本。
	if not old.is_empty() and not _decode(old).is_empty():
		if DirAccess.rename_absolute(path, path + ".bak") != OK:
			error = "无法备份原图纸，已取消保存"
			return false
	if DirAccess.rename_absolute(temp, path) != OK:
		error = "未能保存图纸，请尝试读取上一版"
		return false
	return true
