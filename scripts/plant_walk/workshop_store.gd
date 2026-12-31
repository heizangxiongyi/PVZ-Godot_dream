extends RefCounted
## 工坊存档与离线分享共用同一份数据。0 是工作草稿，1 至 6 是独立手动档。
## 地图编码固定为 ASCII 文本，导入时不会反序列化 Variant 或加载外部资源。

const MAX_CODE_LENGTH := 4096
const MAX_HINT_LENGTH := 160
const MAX_NAME_LENGTH := 20
const MIN_SIZE := Vector2i(7, 5)
const MAX_SIZE := Vector2i(40, 24)
const VERSION := "GARDEN1"
const WIRE_VERSION := "GARDEN2"
const LOGIC_VERSION := "GARDEN3"
const RADIO_VERSION := "GARDEN4"
const BUSH_VERSION := "GARDEN5"
enum Format { BASE, WIRED, MODULES, WIRELESS, SHRUBS }
const VERSIONS := [VERSION, WIRE_VERSION, LOGIC_VERSION, RADIO_VERSION, BUSH_VERSION]
const PARTY_FILE := "party.txt"
const MAX_PARTY_ID := 128
const MAX_PARTY_BYTES := 4 * MAX_PARTY_ID * 4 + 32
# 这些字符及编号属于第 1 版文件协议，不能按调色板顺序重新编号。
const GROUND := "gNdrRpPmacwbsiuklfD"
const THINGS := ["", "wall", "spawn", "box", "plate1", "plate2", "gate1", "gate2", "lever1", "lever2", "goal"]
# 第 3 版新增物件，顺序固定。后缀为输入线颜色，输出为另一色。
const LOGIC := ["and_g", "or_g", "not_g", "delay_g", "count_g", "latch_g",
		"and_b", "or_b", "not_b", "delay_b", "count_b", "latch_b"]
# V4 只扩展物件编号，23..38 为产生器，39..54 为接收器。档位固定为两位十进制。
const RADIO := ["tx_01", "tx_02", "tx_03", "tx_04", "tx_05", "tx_06", "tx_07", "tx_08",
		"tx_09", "tx_10", "tx_11", "tx_12", "tx_13", "tx_14", "tx_15", "tx_16",
		"rx_01", "rx_02", "rx_03", "rx_04", "rx_05", "rx_06", "rx_07", "rx_08",
		"rx_09", "rx_10", "rx_11", "rx_12", "rx_13", "rx_14", "rx_15", "rx_16"]
# V5 只保存初始灌木。试玩时的火焰和烧毁状态不写入作品。
const BUSHES := ["bush", "dry_bush"]
const ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

var error := ""
var recovered := false
var _folder: String


func _init(directory: String = "user://garden_workshop") -> void:
	_folder = directory


func blueprint_directory() -> String:
	return _folder.path_join("blueprints")


# 队伍只属于本机。每行一个 ID，顺序即出场顺序。只从可用角色中取值，
# 不把文件内容当成资源路径或对象，也不把队伍写入地图、图纸和分享码。
func _party_pool(allowed: Array) -> Dictionary:
	var pool := {}
	for id in allowed:
		if _valid_text(id, MAX_PARTY_ID) and not id.strip_edges().is_empty():
			pool[id] = true
	return pool


func _checked_party(party: Array, pool: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if party.size() != 4:
		return []
	for id in party:
		if not id is String or not pool.has(id) or result.has(id):
			return []
		result.append(id)
	return result


func _party_text(party: Array[String]) -> String:
	var body := "PARTY1\n" + "\n".join(PackedStringArray(party))
	return body + "\n" + body.sha256_text().left(12)


func _read_party(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var length := file.get_length()
	if length > MAX_PARTY_BYTES:
		file.close()
		return ""
	var bytes := file.get_buffer(length)
	file.close()
	var text := bytes.get_string_from_utf8()
	return text if bytes.size() == length and text.to_utf8_buffer() == bytes else ""


func load_party(allowed: Array, defaults: Array) -> Array[String]:
	error = ""
	var pool := _party_pool(allowed)
	var path := _folder.path_join(PARTY_FILE)
	if FileAccess.file_exists(path):
		var text := _read_party(path)
		var lines := text.split("\n")
		if lines.size() == 6:
			var party := _checked_party(Array(lines.slice(1,5)), pool)
			if not party.is_empty() and _party_text(party) == text:
				return party
		error = "队伍配置已损坏或有角色不可用，已恢复默认队伍"
	var fallback := _checked_party(defaults, pool)
	if not fallback.is_empty():
		return fallback
	if pool.size() < 4:
		error = "可用角色不足四个"
		return []
	error = "默认队伍无效，已选用前四个可用角色"
	return _checked_party(pool.keys().slice(0,4), pool)


func save_party(party: Array, allowed: Array) -> bool:
	error = ""
	var checked := _checked_party(party, _party_pool(allowed))
	if checked.is_empty():
		error = "请选用四个互不相同的可用角色"
		return false
	var path := _folder.path_join(PARTY_FILE)
	var text := _party_text(checked)
	if _read_party(path) == text:
		return true
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		error = "无法建立工坊存档目录"
		return false
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		error = "无法写入队伍配置"
		return false
	file.store_string(text)
	file.close()
	if _read_party(temp) != text or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		error = "队伍配置保存失败"
		return false
	return true


# 深水仅记录原始水面。用箱子铺出的浮桥属于本次试玩，不占用物件编号。
static func can_place(terrain: String, occupied: bool) -> bool:
	return terrain != "D" or not occupied


static func valid_mask(mask: Variant) -> bool:
	return mask is int and mask >= 1 and mask <= 3


# V2 在原数据后追加线路。每字节从最低位起放四格，按行存，末字节空位必须为零。
# 1 为金线，2 为蓝线，3 为两线绝缘交叉。空白作品仍写回旧版。
static func wire_length(size: Vector2i) -> int:
	return (size.x * size.y + 3) >> 2


static func pack_wires(wires: Dictionary, size: Vector2i) -> PackedByteArray:
	var packed := PackedByteArray()
	packed.resize(wire_length(size))
	packed.fill(0)
	for cell: Vector2i in wires:
		var index := cell.y * size.x + cell.x
		var mask: int = wires[cell]
		packed[index >> 2] |= mask << ((index & 3) * 2)
	return packed


static func unpack_wires(packed: PackedByteArray, size: Vector2i) -> Dictionary:
	if packed.size() != wire_length(size) or packed.is_empty():
		return {}
	var used_bits := (size.x * size.y & 3) * 2
	if used_bits != 0 and (packed[-1] >> used_bits) != 0:
		return {}
	var wires: Dictionary[Vector2i, int] = {}
	for y in size.y:
		for x in size.x:
			var index := y * size.x + x
			var mask := (packed[index >> 2] >> ((index & 3) * 2)) & 3
			if mask:
				wires[Vector2i(x, y)] = mask
	return wires


static func object_kinds() -> Array:
	return THINGS + LOGIC + RADIO + BUSHES


# 每次保存按实际内容选择最早能完整表示它的协议。地图和图纸共用判定。
static func format_for(max_kind: int, wired: bool) -> int:
	if max_kind >= THINGS.size() + LOGIC.size() + RADIO.size():
		return Format.SHRUBS
	if max_kind >= THINGS.size() + LOGIC.size():
		return Format.WIRELESS
	if max_kind >= THINGS.size():
		return Format.MODULES
	return Format.WIRED if wired else Format.BASE


# V3 至 V5 每格两个字节，先写六位物件和两位导线，再写地形。高三位固定为 111，
# 因此第二字节一定超出 V1/V2 的地块编号，误改版本号也无法当旧图读入。
# 40×24 满图加最长 UTF-8 标题、提示和校验字段，分享码最多 3549 字符。
static func append_extended_tile(bytes: PackedByteArray, terrain: int, kind: int, mask: int) -> void:
	bytes.append((kind << 2) | mask)
	bytes.append(0xe0 | terrain)


# 地图和图纸共用编号检查。调用方先校验总长度，再逐格取地形、物件和导线。
static func read_tile(bytes: PackedByteArray, index: int, format_id: int) -> Vector3i:
	var value := bytes[index]
	if format_id >= Format.MODULES:
		var terrain := bytes[index + 1] - 0xe0
		var kind := value >> 2
		var limit := THINGS.size() + LOGIC.size()
		if format_id >= Format.WIRELESS:
			limit += RADIO.size()
		if format_id == Format.SHRUBS:
			limit += BUSHES.size()
		if terrain >= 0 and terrain < GROUND.length() and kind < limit:
			return Vector3i(terrain, kind, value & 3)
	elif value < GROUND.length() * THINGS.size():
		return Vector3i(floori(float(value) / THINGS.size()), value % THINGS.size(), 0)
	return Vector3i(-1, -1, -1)


func _valid_text(value: Variant, limit: int) -> bool:
	if not value is String or value.length() > limit:
		return false
	for i in value.length():
		if value.unicode_at(i) < 32:
			return false
	return true


func _validate(data: Dictionary) -> String:
	if not _valid_text(data.get("name"), MAX_NAME_LENGTH) or data.name.strip_edges().is_empty():
		return "地图名需要 1 至 20 个字符"
	if not _valid_text(data.get("hint", ""), MAX_HINT_LENGTH):
		return "提示请使用 160 字以内的单行文字"
	if not data.get("rows") is PackedStringArray or data.rows.is_empty():
		return "缺少地形数据"
	var size := Vector2i(data.rows[0].length(), data.rows.size())
	if size.clamp(MIN_SIZE, MAX_SIZE) != size:
		return "地图应为 7 至 40 列、5 至 24 行"
	for row: String in data.rows:
		if row.length() != size.x:
			return "每一行地形的长度必须相同"
		for tile in row:
			if not GROUND.contains(tile):
				return "存在无法识别的地形"
	var bounds := Rect2i(Vector2i.ZERO, size)
	if not data.get("spawn") is Vector2i or not bounds.has_point(data.spawn):
		return "请在地图内设置出生点"
	if not data.get("walls") is Array or not data.get("objects") is Dictionary:
		return "缺少墙体或机关图层"
	# 导线是独立层，可从物件、墙体和任意地形下穿过。
	if data.has("wires"):
		if not data.wires is Dictionary or data.wires.size() > size.x * size.y:
			return "导线图层格式错误"
		for pos in data.wires:
			if not pos is Vector2i or not bounds.has_point(pos) or not valid_mask(data.wires[pos]):
				return "导线越界或线路类型无效"
	var kinds := object_kinds()
	var occupied := {data.spawn: true}
	for cell in data.walls:
		if not cell is Vector2i or not bounds.has_point(cell) or occupied.has(cell):
			return "墙体越界、重复或占用了出生点"
		occupied[cell] = true
	for cell in data.objects:
		if not cell is Vector2i or not bounds.has_point(cell) or occupied.has(cell):
			return "机关越界或占用了墙体、出生点"
		if not data.objects[cell] is String or kinds.find(data.objects[cell]) < 3:
			return "存在无法识别的机关"
		occupied[cell] = true
	for cell: Vector2i in occupied:
		if not can_place(data.rows[cell.y][cell.x], true):
			return "深水格不能放置墙体、机关或出生点"
	return ""


func encode(data: Dictionary) -> String:
	error = _validate(data)
	if not error.is_empty():
		return ""
	var title: PackedByteArray = data.name.to_utf8_buffer()
	var hint: PackedByteArray = data.get("hint", "").to_utf8_buffer()
	var rows: PackedStringArray = data.rows
	var bytes := PackedByteArray([rows[0].length(), rows.size(), title.size(), hint.size() & 255, hint.size() >> 8])
	bytes.append_array(title)
	bytes.append_array(hint)
	var layer: Dictionary = data.objects.duplicate()
	var kinds := object_kinds()
	var max_kind := 0
	for key: String in layer.values():
		max_kind = maxi(max_kind, kinds.find(key))
	var wires: Dictionary = data.get("wires", {})
	var format_id := format_for(max_kind, not wires.is_empty())
	layer[data.spawn] = "spawn"
	for cell in data.walls:
		layer[cell] = "wall"
	# V1、V2 继续按旧版逐行游程编码。
	var last := -1
	for y in rows.size():
		for x in rows[y].length():
			var pos := Vector2i(x, y)
			var kind := kinds.find(layer.get(pos, ""))
			var terrain := GROUND.find(rows[y][x])
			if format_id >= Format.MODULES:
				append_extended_tile(bytes, terrain, kind, wires.get(pos, 0))
				continue
			var tile := terrain * THINGS.size() + kind
			if tile == last and bytes[-2] < 255:
				bytes[-2] += 1
			else:
				bytes.append(1)
				bytes.append(tile)
				last = tile
	if format_id == Format.WIRED:
		bytes.append_array(pack_wires(wires, Vector2i(rows[0].length(), rows.size())))
	var body := Marshalls.raw_to_base64(bytes)
	return "%s.%s.%s" % [VERSIONS[format_id], body, body.sha256_text().left(12)]


func decode(code: String) -> Dictionary:
	error = "分享码格式不正确"
	if code.length() > MAX_CODE_LENGTH:
		error = "分享码过长"
		return {}
	var parts := code.strip_edges().split(".")
	var format_id := VERSIONS.find(parts[0]) if parts.size() == 3 else -1
	if format_id < 0:
		error = "请使用 GARDEN1 至 GARDEN5 分享码"
		return {}
	var body := parts[1]
	if body.is_empty() or body.length() % 4 != 0 or parts[2] != body.sha256_text().left(12):
		error = "分享码不完整或已损坏"
		return {}
	var plain := body.rstrip("=")
	if body.length() - plain.length() > 2:
		return {}
	for ch in plain:
		if not ALPHABET.contains(ch):
			return {}
	var bytes := Marshalls.base64_to_raw(body)
	if bytes.size() < 8 or Marshalls.raw_to_base64(bytes) != body:
		return {}
	var size := Vector2i(bytes[0], bytes[1])
	if size.clamp(MIN_SIZE, MAX_SIZE) != size:
		error = "分享码中的地图尺寸不受支持"
		return {}
	var name_end := 5 + bytes[2]
	var offset := name_end + bytes.decode_u16(3)
	var end := bytes.size()
	if format_id == Format.WIRED:
		end -= wire_length(size)
	if offset > end - 2 or (end - offset) % 2 != 0:
		return {}
	var name_bytes := bytes.slice(5, name_end)
	var hint_bytes := bytes.slice(name_end, offset)
	var title := name_bytes.get_string_from_utf8()
	var hint := hint_bytes.get_string_from_utf8()
	if title.to_utf8_buffer() != name_bytes or hint.to_utf8_buffer() != hint_bytes:
		return {}
	var rows := PackedStringArray()
	var walls: Array[Vector2i] = []
	var objects: Dictionary[Vector2i, String] = {}
	var spawn := Vector2i(-1, -1)
	var count := 0
	var row := ""
	var total := size.x * size.y
	var extended := format_id >= Format.MODULES
	if extended and end - offset != total * 2:
		return {}
	var kinds := object_kinds()
	var max_kind := 0
	var wires := {}
	for i in range(offset, end, 2):
		var length := 1 if extended else bytes[i]
		var tile := read_tile(bytes, i if extended else i + 1, format_id)
		if length == 0 or count + length > total or tile.x < 0:
			return {}
		var terrain := GROUND[tile.x]
		var kind: String = kinds[tile.y]
		max_kind = maxi(max_kind, tile.y)
		for j in length:
			var cell := Vector2i(row.length(), rows.size())
			if tile.z:
				wires[cell] = tile.z
			match kind:
				"spawn":
					if spawn.x >= 0:
						return {}
					spawn = cell
				"wall": walls.append(cell)
				"": pass
				_: objects[cell] = kind
			row += terrain
			if row.length() == size.x:
				rows.append(row)
				row = ""
		count += length
	if count != total:
		return {}
	var data := {"name": title, "hint": hint, "rows": rows, "walls": walls, "objects": objects, "spawn": spawn}
	if format_id == Format.WIRED:
		wires = unpack_wires(bytes.slice(end), size)
		if wires.is_empty():
			error = "导线图层为空或数据损坏"
			return {}
	if format_for(max_kind, not wires.is_empty()) != format_id:
		return {}
	if not wires.is_empty():
		data["wires"] = wires
	error = _validate(data)
	return data if error.is_empty() else {}


func _path(slot: int) -> String:
	return _folder.path_join("map_%d.txt" % slot)


func has_slot(slot: int) -> bool:
	if slot < 0 or slot > 6:
		return false
	var path := _path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func _read(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_CODE_LENGTH:
		return ""
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var text := bytes.get_string_from_ascii()
	return text if text.length() == bytes.size() else ""


func load_slot(slot: int) -> Dictionary:
	recovered = false
	if not has_slot(slot):
		error = "该存档不存在"
		return {}
	var path := _path(slot)
	var data := decode(_read(path))
	if data.is_empty():
		data = decode(_read(path + ".bak"))
		recovered = not data.is_empty()
	if data.is_empty():
		error = "存档损坏，未找到可用备份"
	return data


func save_slot(slot: int, data: Dictionary) -> bool:
	recovered = false
	if slot < 0 or slot > 6:
		error = "无效的存档位"
		return false
	var code := encode(data)
	if code.is_empty():
		return false
	var path := _path(slot)
	var temp := path + ".tmp"
	var backup := path + ".bak"
	var old := _read(path)
	if old == code:
		return true
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		error = "无法建立工坊存档目录"
		return false
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		error = "无法写入工坊存档"
		return false
	file.store_string(code)
	file.close()
	if _read(temp) != code:
		error = "存档写入不完整，请检查磁盘空间"
		return false
	# 先校验临时文件，再轮转上一份有效存档。坏档不能覆盖唯一的好备份。
	if not old.is_empty() and not decode(old).is_empty():
		if DirAccess.rename_absolute(path, backup) != OK:
			error = "无法备份原存档，已取消保存"
			return false
	if DirAccess.rename_absolute(temp, path) != OK:
		error = "保存未完成，可以尝试读取上次的备份"
		return false
	error = ""
	return true
