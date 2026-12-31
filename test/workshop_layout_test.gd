extends "res://test/workshop_test_tree.gd"
# godot --headless --script res://test/workshop_layout_test.gd
const Layout := preload("res://scripts/plant_walk/workshop_layout.gd")


func _initialize() -> void:
	var original := {
		"name": "青石小院", "hint": "推箱开门。", "spawn": Vector2i(4, 3),
		"rows": PackedStringArray([
			"cccccccccc", "gNdrRpPmac", "gggggggggg", "kkkkkkkkkk",
			"iiiiiiiiii", "bbbbbbbbbb", "dddddddddd", "fffffffffN",
		]),
		"walls": [Vector2i(0, 0), Vector2i(1, 1), Vector2i(7, 5), Vector2i(8, 6)],
		"objects": {Vector2i(2, 2): "plate1", Vector2i(6, 5): "box", Vector2i(9, 7): "goal"},
	}
	var before := original.duplicate(true)
	for y in 3:
		for x in 3:
			var anchor := Vector2i(x, y)
			var grown := Layout.resized(original, Vector2i(13, 11), anchor)
			var offset := Vector2i([0, 1, 3][x], [0, 1, 3][y])
			assert(grown.spawn == original.spawn + offset)
			assert(grown.name == original.name and grown.hint == original.hint)
			for row in 11:
				var expected := "ggggggggggggg"
				if row >= offset.y and row < offset.y + 8:
					expected = "g".repeat(offset.x) + original.rows[row - offset.y] + "g".repeat(3 - offset.x)
				assert(grown.rows[row] == expected)
			assert(Layout.resized(grown, Vector2i(10, 8), anchor) == original)
			var shrunk := Layout.resized(original, Vector2i(7, 5), anchor)
			assert(shrunk.spawn == original.spawn - offset)
	var crop := Layout.resized(original, Vector2i(7, 5), Vector2i.ONE)
	assert(crop.rows == PackedStringArray(["NdrRpPm", "ggggggg", "kkkkkkk", "iiiiiii", "bbbbbbb"]))
	assert(crop.walls == [Vector2i(0, 0), Vector2i(6, 4)])
	assert(crop.objects == {Vector2i(1, 1): "plate1", Vector2i(5, 4): "box"})
	var mixed := Layout.resized(original, Vector2i(14, 6), Vector2i.ONE)
	assert(mixed.spawn == Vector2i(6, 2) and mixed.rows[0] == "gggNdrRpPmacgg")
	var copy := Layout.resized(original, Vector2i(10, 8), Vector2i.ONE)
	assert(copy == original)
	copy.walls.clear()
	copy.objects.clear()
	copy.rows[0] = "gggggggggg"
	assert(original == before)
	var edge := original.merged({"spawn": Vector2i(9, 6)}, true)
	assert(Layout.resized(edge, Vector2i(7, 5), Vector2i.ONE).is_empty())
	assert(Layout.resized(edge, Vector2i(7, 5), Vector2i(2, 2)).spawn == Vector2i(6, 3))
	for bad in [Vector2i(6, 5), Vector2i(7, 4), Vector2i(41, 10), Vector2i(40, 25)]:
		assert(Layout.resized(original, bad, Vector2i.ZERO).is_empty())
	var largest := Layout.resized(original, Vector2i(40, 24), Vector2i.ZERO)
	assert(largest.rows.size() == 24 and largest.rows[23].length() == 40)
	var rows := PackedStringArray(["ggdgg", "gddgg", "dggdd"])
	var connected := Layout.region(rows, Vector2i.ZERO)
	assert(connected.size() == 3 and connected.has(Vector2i.RIGHT) and connected.has(Vector2i.DOWN))
	assert(Layout.region(rows, Vector2i(4, 1)).size() == 4)
	assert(Layout.region(rows, Vector2i(2, 2)).size() == 2)
	assert(Layout.region(rows, Vector2i(0, 2)).size() == 1)
	assert(Layout.region(PackedStringArray(), Vector2i.ZERO).is_empty())
	for outside in [Vector2i.LEFT, Vector2i.UP, Vector2i(5, 0), Vector2i(1, 3)]:
		assert(Layout.region(rows, outside).is_empty())
	var grass := PackedStringArray()
	for i in 24:
		grass.append("g".repeat(40))
	assert(Layout.region(grass, Vector2i(39, 23)).size() == 960)
	_test_transforms()
	print("WORKSHOP_LAYOUT_OK")
	quit()


func _test_transforms() -> void:
	var patch := {"size": Vector2i(3, 2), "cells": [
		[Vector2i(0, 0), "g", true, ""], [Vector2i(1, 0), "b", false, "box"], [Vector2i(2, 0), "f", false, "lever2"],
		[Vector2i(0, 1), "d", false, "goal"], [Vector2i(1, 1), "i", false, ""], [Vector2i(2, 1), "w", false, "plate1"],
	]}
	var before := patch.duplicate(true)
	var cw := Layout.transformed(patch, "rotate")
	assert(cw.size == Vector2i(2, 3))
	assert(cw.cells == [
		[Vector2i(0, 0), "d", false, "goal"], [Vector2i(1, 0), "g", true, ""],
		[Vector2i(0, 1), "i", false, ""], [Vector2i(1, 1), "b", false, "box"],
		[Vector2i(0, 2), "w", false, "plate1"], [Vector2i(1, 2), "f", false, "lever2"],
	])
	var ccw := Layout.transformed(patch, "ccw")
	assert(ccw.size == cw.size and ccw.cells[0] == [Vector2i.ZERO, "f", false, "lever2"])
	assert(Layout.transformed(ccw, "rotate") == patch)
	assert(Layout.transformed(cw, "ccw") == patch)
	var horizontal := Layout.transformed(patch, "flip_h")
	var vertical := Layout.transformed(patch, "flip_v")
	assert(horizontal.size == patch.size and horizontal.cells[0] == [Vector2i.ZERO, "f", false, "lever2"])
	assert(vertical.size == patch.size and vertical.cells[0] == [Vector2i.ZERO, "d", false, "goal"])
	assert(Layout.transformed(horizontal, "flip_h") == patch)
	assert(Layout.transformed(vertical, "flip_v") == patch)
	var half := Layout.transformed(cw, "rotate")
	assert(Layout.transformed(horizontal, "flip_v") == half)
	assert(Layout.transformed(half, "rotate") == ccw)
	assert(Layout.transformed(horizontal, "rotate") == Layout.transformed(cw, "flip_v"))
	var column := {"size": Vector2i(1, 2), "cells": [
		[Vector2i.ZERO, "m", false, "gate2"], [Vector2i.DOWN, "k", true, ""],
	]}
	assert(Layout.transformed(column, "flip_h") == column)
	var line := Layout.transformed(column, "rotate")
	assert(line.size == Vector2i(2, 1))
	assert(line.cells == [[Vector2i.ZERO, "k", true, ""], [Vector2i.RIGHT, "m", false, "gate2"]])
	assert(Layout.transformed(line, "ccw") == column)
	cw.cells[0][1] = "u"
	cw.cells[1][2] = false
	cw.cells[5][3] = "lever1"
	cw.cells.clear()
	assert(patch == before)
	assert(Layout.transformed({}, "rotate").is_empty())
	assert(Layout.transformed(patch, "unknown").is_empty())
