@tool
extends Node2D
## 每个字符是一格。场景、画笔和移动检测使用同一张地形表。
const TILE := 80
const SHEET := preload("res://scenes/plant_walk/garden_surfaces.png")
const LAWN := preload("res://scenes/plant_walk/day_grass_light.png")
const DARK := preload("res://scenes/plant_walk/day_grass_dark.png")
const DIRT := preload("res://assets/image/background/background1unsodded.jpg")
const NIGHT := preload("res://assets/image/background/background2.jpg")
const STREET := preload("res://assets/image/background/background1.jpg")
const ROOF := preload("res://assets/image/background/background5.jpg")
const NIGHT_ROOF := preload("res://assets/image/background/background6boss.jpg")
const WATER := preload("res://assets/image/background/pool.jpg")
const NIGHT_WATER := preload("res://assets/image/background/pool_night.jpg")
const WAVES := preload("res://shaders/my_shader/main_game_pool.gdshader")

# 名称、贴图、连续取样区、重复周期（格）、验证用移速。图集每块向内缩，避免过滤串色。
const TYPES := {
	"g": ["日间草坪", LAWN, Rect2(16,18,126,129), Vector2i.ONE, 1.0],
	"N": ["夜间草坪", NIGHT, Rect2(336,94,640,384), Vector2i(8,4), 1.0],
	"d": ["裸土", DIRT, Rect2(282,130,640,400), Vector2i(8,5), 0.9],
	"r": ["日间屋瓦", ROOF, Rect2(664,172,316,251), Vector2i(4,3), 1.0],
	"R": ["夜间屋瓦", NIGHT_ROOF, Rect2(664,172,316,251), Vector2i(4,3), 1.0],
	"p": ["日间泳池", WATER, Rect2(28,25,660,120), Vector2i(8,3), 0.65],
	"P": ["夜间泳池", NIGHT_WATER, Rect2(28,25,660,120), Vector2i(8,3), 0.65],
	# 工坊的河面独立绘制。只有浮桥能通行，走在桥上的速度与栈道相同。
	"D": ["深水", NIGHT_WATER, Rect2(70,24,580,112), Vector2i(7,2), 1.1],
	"m": ["大理石", STREET, Rect2(1006,414,78,82), Vector2i.ONE, 1.1],
	"a": ["柏油路", STREET, Rect2(1124,316,66,80), Vector2i.ONE, 1.25],
	"c": ["卵石路", SHEET, Rect2(2,2,413,413), Vector2i(4,4), 1.0],
	"w": ["木栈道", SHEET, Rect2(420,2,413,413), Vector2i(3,3), 1.1],
	"b": ["红砖路", SHEET, Rect2(839,2,413,413), Vector2i.ONE, 1.1],
	"s": ["沙地", SHEET, Rect2(2,420,413,413), Vector2i(4,4), 0.75],
	"i": ["冰面", SHEET, Rect2(420,420,413,413), Vector2i(4,4), 1.45],
	"u": ["泥沼", SHEET, Rect2(839,420,413,413), Vector2i(4,4), 0.5],
	"k": ["青石板", SHEET, Rect2(2,838,413,413), Vector2i(4,4), 1.0],
	"l": ["熔岩岩层", SHEET, Rect2(420,838,413,413), Vector2i(4,4), 0.8],
	"f": ["三叶草花丛", SHEET, Rect2(839,838,413,413), Vector2i(4,4), 0.85],
}

@export var rows: PackedStringArray:
	set(value):
		rows = value
		queue_redraw()
		if is_instance_valid(water_layer):
			water_layer.queue_redraw()
			rim.queue_redraw()
var water_layer: Node2D
var rim: Node2D


func _ready() -> void:
	water_layer = Node2D.new()
	var waves := ShaderMaterial.new()
	waves.shader = WAVES
	waves.set_shader_parameter("ripple_strength", 0.006)
	waves.set_shader_parameter("color_blend", 0.04)
	waves.set_shader_parameter("ripple_scale", 8.0)
	waves.set_shader_parameter("ripple_speed", 0.25)
	water_layer.material = waves
	add_child(water_layer)
	water_layer.draw.connect(_draw_water)
	rim = Node2D.new()
	add_child(rim)
	rim.draw.connect(_draw_rim)


func dimensions() -> Vector2i:
	return Vector2i(rows[0].length(), rows.size()) if not rows.is_empty() else Vector2i.ZERO


func at(cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return ""
	return rows[cell.y][cell.x]


func paint(cell: Vector2i, key: String) -> void:
	if at(cell) == "" or at(cell) == key or not TYPES.has(key):
		return
	var line := rows[cell.y]
	line[cell.x] = key
	rows[cell.y] = line
	rim.queue_redraw()
	queue_redraw()
	water_layer.queue_redraw()


static func preview(key: String) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = TYPES[key][1]
	var region: Rect2 = TYPES[key][2]
	var side := minf(region.size.x,region.size.y)
	icon.region = Rect2(region.get_center() - Vector2.ONE*side*0.5, Vector2.ONE*side)
	icon.filter_clip = true
	return icon


# 以整张地图为纹理坐标系，改动邻格不改变已有纹理的位置。
# 奇数周期反向取样，跨区块时两边共享同一条边。
func _surface(layer: Node2D, cell: Vector2i, key: String) -> void:
	var data: Array = TYPES[key]
	var period: Vector2i = data[3]
	var rect := Rect2(cell * TILE, Vector2.ONE * TILE)
	var image: Texture2D = data[1]
	var region: Rect2 = data[2]
	if key == "g":
		if (cell.x + cell.y) % 2 == 1:
			image = DARK
			region.position.y += 3.0
		var scale_factor := rect.size / region.size
		layer.draw_texture_rect(image, Rect2(rect.position - region.position * scale_factor, image.get_size() * scale_factor), false)
		return
	# 水池和夜草的连续区尽量取自一段原图，避免池心出现镜面对称。
	var sample_cell := cell
	match key:
		"p": sample_cell += Vector2i(3, 0)
		"P": sample_cell += Vector2i(2, 0)
		"N": sample_cell += Vector2i(3,0)
		"l", "i", "u", "s", "k": sample_cell += Vector2i(0,2)
	var index := sample_cell % period
	for axis in 2:
		if (period[axis] > 1 or key == "a") and (sample_cell / period)[axis] % 2 == 1:
			index[axis] = period[axis] - 1 - index[axis]
			rect.size[axis] *= -1
	region.size /= Vector2(period)
	region.position += Vector2(index) * region.size
	var shade := Color("#d4e7fa") if key == "N" and (cell.x + cell.y) % 2 == 1 else Color.WHITE
	layer.draw_texture_rect_region(image, rect, region, shade, false, true)


func _draw() -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key := rows[y][x]
			if TYPES.has(key) and key not in ["p", "P", "g", "D"]:
				_surface(self, Vector2i(x,y), key)
	# 草尖覆盖相邻地面，池沿和水面最后画。
	for y in rows.size():
		for x in range(rows[y].length() - 1, -1, -1):
			var cell := Vector2i(x,y)
			var key := at(cell)
			var pos := Vector2(cell * TILE)
			if key == "g":
				_surface(self, cell, key)
			elif key == "a":
				draw_rect(Rect2(pos + Vector2(37,16), Vector2(6,48)), Color("#fff2bc"))
			elif key == "m":
				draw_rect(Rect2(pos, Vector2.ONE * TILE), Color("#aa865e"), false, 1.5)
			elif key == "w":
				for side in [Vector2i.UP, Vector2i.DOWN]:
					if at(cell + side) != key:
						var start := pos + Vector2(0, 4 if side.y < 0 else 76)
						draw_line(start, start + Vector2(80,0), Color("#58301c"), 9)
						draw_line(start, start + Vector2(80,0), Color("#f6bc64"), 4)
						draw_circle(start + Vector2(12,0), 3.5, Color("#593920"))


func _draw_water() -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key := rows[y][x]
			if key in ["p", "P"]:
				_surface(water_layer, Vector2i(x,y), key)



# 同类水面共用池壁，栈道与水面相接时只保留桥的阴影。
func _draw_rim() -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key := rows[y][x]
			if key not in ["p","P"]:
				continue
			var tile := Vector2i(x,y)
			var pale := Color("#ffeddc") if key == "p" else Color("#9ea2da")
			var color := Color("#c9acac") if key == "p" else Color("#72669e")
			for normal in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var neighbor := at(tile + normal)
				if neighbor == key:
					continue
				var along := Vector2(normal.y,-normal.x)
				var start := (Vector2(tile)+Vector2.ONE*0.5+Vector2(normal)*0.5-along*0.5)*TILE
				var end := start + along*TILE
				var inward := -Vector2(normal)
				rim.draw_line(start+inward*7,end+inward*7,Color("#08254575"),14)
				if neighbor == "w":
					continue
				rim.draw_line(start+inward*5,end+inward*5,Color("#342943"),10)
				rim.draw_line(start+inward*4,end+inward*4,color,8)
				rim.draw_line(start+inward*2,end+inward*2,pale,4)
				rim.draw_line(start+along*6,start+along*7+inward*8,Color("#38223488"),1.5,true)
