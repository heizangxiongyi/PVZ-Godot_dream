extends Node2D
## 墙体占用脚下的一格，图像向上延伸一格。地面地图独立保存。
const Masonry := preload("res://scripts/plant_walk/garden_masonry.gd")
const TILE := 80
const DIRECTIONS := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
@export var layout: Array[Vector2i] = []
var blocks: Dictionary[Vector2i, Sprite2D] = {}
var veil := ShaderMaterial.new()
var atlas: SubViewport
var bounds: Rect2i
var cursor: Sprite2D
var fading: Dictionary[Vector2i, bool] = {}


func _ready() -> void:
	veil.shader = preload("res://shaders/garden_wall_fade.gdshader")
	atlas = SubViewport.new()
	atlas.size = Vector2i(Masonry.PITCH) * 4 * Masonry.RES
	atlas.disable_3d = true
	atlas.transparent_bg = true
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(atlas)
	atlas.add_child(Masonry.new())
	cursor = _sprite()
	cursor.z_index = 200
	cursor.modulate = Color(1,1,1,0.55)
	cursor.hide()


func setup(size: Vector2i) -> void:
	bounds = Rect2i(Vector2i.ZERO,size)
	replace(layout)


func _sprite() -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = atlas.get_texture()
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.scale = Vector2.ONE / Masonry.RES
	add_child(sprite)
	return sprite


func has_wall(cell: Vector2i) -> bool:
	return blocks.has(cell)


func mask_at(cell: Vector2i) -> int:
	var mask := 0
	for i in 4:
		if has_wall(cell + DIRECTIONS[i]):
			mask |= 1 << i
	return mask


func replace(cells: Array) -> void:
	for cell: Vector2i in blocks.keys():
		if not cells.has(cell):
			set_wall(cell,false)
	for cell: Vector2i in cells:
		set_wall(cell,true)


func set_wall(cell: Vector2i, present: bool) -> void:
	if not bounds.has_point(cell) or has_wall(cell) == present:
		return
	if present:
		var block := _sprite()
		block.position = Vector2(cell + Vector2i.UP) * TILE
		block.z_index = cell.y * 2 + 2
		blocks[cell] = block
		block.region_rect = Masonry.region(mask_at(cell))
	else:
		blocks[cell].hide()
		blocks[cell].queue_free()
		blocks.erase(cell)
		fading.erase(cell)
	for dir: Vector2i in DIRECTIONS:
		var other := cell + dir
		if has_wall(other):
			blocks[other].region_rect = Masonry.region(mask_at(other))
	queue_redraw()


func _draw() -> void:
	# 投影只出现在外沿，和脚下的地砖分开绘制。
	for cell: Vector2i in blocks:
		var p := Vector2(cell*TILE)
		if not has_wall(cell+Vector2i.DOWN):
			_shadow(p+Vector2(0,80),Vector2(80,0),Vector2(6,17))
		if not has_wall(cell+Vector2i.RIGHT):
			_shadow(p+Vector2(80,0),Vector2(0,80),Vector2(16,8))


func _shadow(a: Vector2, length: Vector2, shift: Vector2) -> void:
	var b := a + length
	var dark := Color("#190f218a")
	var clear := Color("#190f2100")
	draw_polygon(PackedVector2Array([a,b,b+shift,a+shift]),
			PackedColorArray([dark,dark,clear,clear]))


func preview(cell: Vector2i, enabled: bool) -> void:
	cursor.visible = enabled and bounds.has_point(cell) and not has_wall(cell)
	if cursor.visible:
		cursor.position = Vector2(cell + Vector2i.UP) * TILE
		cursor.region_rect = Masonry.region(mask_at(cell))


func show_floor(show: bool) -> void:
	modulate.a = 0.36 if show else 1.0
	for cell: Vector2i in fading:
		blocks[cell].self_modulate.a = 1.0
		blocks[cell].material = null
	fading.clear()


func follow(pot: Node2D, delta: float) -> void:
	# 只检查盆栽实际覆盖的相邻列。门洞里不淡出两旁的墙。
	var foot := pot.position
	var row := floori(foot.y / TILE)
	pot.z_index = row * 2 + 3
	var left := floori((foot.x - 75) / TILE)
	var right := floori((foot.x + 75) / TILE)
	var obscured := has_wall(Vector2i(floori((foot.x - 34) / TILE),row+1)) \
			or has_wall(Vector2i(floori((foot.x + 34) / TILE),row+1))
	if obscured:
		for x in range(left,right+1):
			var cell := Vector2i(x,row+1)
			if has_wall(cell) and not fading.has(cell):
				blocks[cell].material = veil
				fading[cell] = true
	if fading.is_empty():
		return
	veil.set_shader_parameter("focus",to_global(foot - Vector2(0,39)))
	for cell: Vector2i in fading.keys():
		var behind := obscured and cell.y == row+1 and cell.x >= left and cell.x <= right
		var block := blocks[cell]
		block.self_modulate.a = move_toward(block.self_modulate.a,0.4 if behind else 1.0,delta*4.5)
		if not behind and block.self_modulate.a == 1.0:
			block.material = null
			fading.erase(cell)

