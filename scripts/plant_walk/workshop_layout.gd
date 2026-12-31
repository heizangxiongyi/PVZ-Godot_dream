extends RefCounted
## 只操作工坊快照，不修改场景、原图或试玩状态。
const MIN_SIZE := Vector2i(7, 5)
const MAX_SIZE := Vector2i(40, 24)


static func resized(data: Dictionary, size: Vector2i, anchor: Vector2i) -> Dictionary:
	if size.clamp(MIN_SIZE, MAX_SIZE) != size or not Rect2i(0, 0, 3, 3).has_point(anchor):
		return {}
	var rows: PackedStringArray = data.rows
	if rows.is_empty():
		return {}
	var old_size := Vector2i(rows[0].length(), rows.size())
	var delta := size - old_size
	# int 向零取整。尺寸差为奇数时，扩展和裁剪都把多出的一格留给右侧或下侧。
	var offset := Vector2i(int(delta.x * 0.5 * anchor.x), int(delta.y * 0.5 * anchor.y))
	var bounds := Rect2i(Vector2i.ZERO, size)
	var spawn: Vector2i = data.spawn + offset
	if not bounds.has_point(spawn):
		return {}
	var result := data.duplicate(true)
	var terrain := PackedStringArray()
	var empty := "g".repeat(size.x)
	var overlap := bounds.intersection(Rect2i(offset, old_size))
	for y in size.y:
		var line := empty
		if y >= overlap.position.y and y < overlap.end.y:
			var source := rows[y - offset.y]
			line = empty.left(overlap.position.x) + source.substr(overlap.position.x - offset.x, overlap.size.x) + empty.substr(overlap.end.x)
		terrain.append(line)
	result.rows = terrain
	result.spawn = spawn
	result.walls.clear()
	for cell: Vector2i in data.walls:
		if bounds.has_point(cell + offset):
			result.walls.append(cell + offset)
	result.objects.clear()
	for cell: Vector2i in data.objects:
		if bounds.has_point(cell + offset):
			result.objects[cell + offset] = data.objects[cell]
	if data.has("wires"):
		result.wires.clear()
		for cell: Vector2i in data.wires:
			if bounds.has_point(cell + offset):
				result.wires[cell + offset] = data.wires[cell]
	return result


static func _inside(rows: PackedStringArray, cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length()


static func region(rows: PackedStringArray, at: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if not _inside(rows, at):
		return cells
	var kind := rows[at.y][at.x]
	var seen := {at: true}
	cells.append(at)
	# 结果数组同时作为队列，避免递归深度和移除队首的开销。
	var i := 0
	while i < cells.size():
		for dir: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var next := cells[i] + dir
			if seen.has(next) or not _inside(rows, next) or rows[next.y][next.x] != kind:
				continue
			seen[next] = true
			cells.append(next)
		i += 1
	return cells


## 只变换选区中的相对坐标。屏幕坐标的 y 轴向下，旋转后宽高交换。
static func transformed(source: Dictionary, action: String) -> Dictionary:
	if source.is_empty() or action not in ["rotate", "ccw", "flip_h", "flip_v"]:
		return {}
	var size: Vector2i = source.size
	var result := source.duplicate(true)
	if action == "rotate" or action == "ccw":
		result.size = Vector2i(size.y, size.x)
	for item: Array in result.cells:
		var p: Vector2i = item[0]
		match action:
			"rotate":
				item[0] = Vector2i(size.y - 1 - p.y, p.x)
			"ccw":
				item[0] = Vector2i(p.y, size.x - 1 - p.x)
			"flip_h":
				item[0] = Vector2i(size.x - 1 - p.x, p.y)
			"flip_v":
				item[0] = Vector2i(p.x, size.y - 1 - p.y)
	result.cells.sort_custom(_row_first)
	return result


static func _row_first(a: Array, b: Array) -> bool:
	var p: Vector2i = a[0]
	var q: Vector2i = b[0]
	return p.y < q.y or (p.y == q.y and p.x < q.x)
