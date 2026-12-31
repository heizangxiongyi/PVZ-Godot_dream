extends Node2D
## 只读规则层的剩余秒数。整片冰共用一个绘制节点，不创建逐格动画或粒子节点。
const Ground := preload("res://scripts/plant_walk/garden_ground.gd")
const TILE := float(Ground.TILE)
const HALF := TILE * 0.5
const SIDES := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const GROW := 0.22
const GLEAM := 0.32
const BREAK := 0.36
const WARN := 1.0


class Patch:
	var left := 0.0
	var age := 0.0
	var shine := 0.0
	var mask := -1
	var uv := PackedVector2Array()
	var center_uv := Vector2.ZERO


var _frozen: Dictionary[Vector2i, Patch] = {}
var _pieces: Dictionary[Vector2i, float] = {}
var _shapes: Array[PackedVector2Array] = []
var _rims: Array[PackedVector2Array] = []
var _flake := PackedVector2Array()
var _frame := 0.0
var _was_moving := false


func _init() -> void:
	z_index = 0
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# 预制四边裸露与相连的 16 种轮廓，只有两侧都临水的角才削出斜面。
	for mask in 16:
		var hull := PackedVector2Array()
		var rim := PackedVector2Array()
		for i in 4:
			var normal := Vector2(SIDES[i])
			var along := Vector2(SIDES[(i + 1) % 4])
			var corner := (normal - along) * HALF
			if (mask & (1 << i)) == 0:
				hull.append(corner)
				continue
			var trim := 8.0 if mask & (1 << ((i + 3) % 4)) else 0.0
			var far_trim := 8.0 if mask & (1 << ((i + 1) % 4)) else 0.0
			var first := corner + along * trim
			if trim > 0.0:
				var bevel := corner - normal * trim
				hull.append(bevel)
				rim.append(bevel)
				rim.append(first)
			hull.append(first)
			rim.append(first)
			rim.append(corner + along * (TILE - far_trim))
		_shapes.append(hull)
		_rims.append(rim)
	for i in 6:
		var ray := Vector2.from_angle(TAU * i / 6.0)
		_flake.append(Vector2.ZERO)
		_flake.append(ray)
		for side in [-1, 1]:
			_flake.append(ray * 0.54)
			_flake.append(ray * 0.54 + ray.rotated(side * 0.78) * 0.33)


func clear() -> void:
	_frozen.clear()
	_pieces.clear()
	_was_moving = false
	_frame = 0.0
	queue_redraw()


func sync(frozen: Dictionary, delta: float) -> void:
	if frozen.is_empty() and _frozen.is_empty() and _pieces.is_empty():
		return
	var dt := maxf(delta, 0.0)
	var changed := false
	var animate := false
	for pos: Vector2i in _pieces.keys():
		_pieces[pos] += dt
		if _pieces[pos] >= BREAK:
			_pieces.erase(pos)
			changed = true
	for pos: Vector2i in _frozen.keys():
		if not frozen.has(pos):
			_frozen.erase(pos)
			_pieces[pos] = 0.0
			changed = true
	for pos: Vector2i in frozen:
		var left: float = frozen[pos]
		if not _frozen.has(pos):
			var fresh := Patch.new()
			# 从撤销记录恢复一块旧冰时，直接显示它当前的融化阶段。
			fresh.age = 0.0 if left > 2.8 else GROW + GLEAM
			fresh.left = left
			_frozen[pos] = fresh
			_pieces.erase(pos)
			changed = true
		var patch := _frozen[pos]
		patch.age += dt
		patch.shine = maxf(0.0, patch.shine - dt)
		if left > patch.left + 0.02 and patch.age >= GROW:
			patch.shine = GLEAM
		patch.left = left
		animate = animate or patch.age < GROW + GLEAM or patch.shine > 0.0 or left <= WARN
	if changed:
		for pos: Vector2i in _frozen:
			_outline(pos, _frozen[pos], frozen)
	animate = animate or not _pieces.is_empty()
	_frame += dt
	# 稳定阶段沿用已有绘制命令。动效限频，不跟着高刷显示器逐帧重建几何。
	if changed or (_was_moving and not animate) or (animate and _frame >= 1.0 / 36.0):
		_frame = 0.0
		queue_redraw()
	_was_moving = animate


func _outline(pos: Vector2i, patch: Patch, frozen: Dictionary) -> void:
	var mask := 0
	for i in 4:
		if not frozen.has(pos + SIDES[i]):
			mask |= 1 << i
	if mask == patch.mask:
		return
	patch.mask = mask
	# 与 garden_ground 一样镜像折返。逐顶点映射，结霜逐渐铺开时纹理仍固定在地上。
	var region: Rect2 = Ground.TYPES["i"][2]
	var period := Vector2(Ground.TYPES["i"][3])
	var sheet_size := Ground.SHEET.get_size()
	var grid := Vector2(pos) + Vector2(0.5, 2.5)
	var phase := grid / period
	var folded := Vector2(1.0 - absf(fposmod(phase.x, 2.0) - 1.0), 1.0 - absf(fposmod(phase.y, 2.0) - 1.0))
	var direction := Vector2(1.0 if fposmod(phase.x, 2.0) < 1.0 else -1.0, 1.0 if fposmod(phase.y, 2.0) < 1.0 else -1.0)
	patch.center_uv = (region.position + region.size * folded) / sheet_size
	var slope := region.size / period / sheet_size / TILE * direction
	patch.uv.clear()
	for p: Vector2 in _shapes[mask]:
		patch.uv.append(patch.center_uv + p * slope)


func _draw() -> void:
	for pos: Vector2i in _frozen:
		var patch := _frozen[pos]
		var center := (Vector2(pos) + Vector2.ONE * 0.5) * TILE
		draw_set_transform(center, 0.0, Vector2.ONE)
		_surface(patch)
		if patch.age < GROW + GLEAM:
			_crystal(center, patch.age / (GROW + GLEAM))
		if patch.shine > 0.0:
			_reflection(1.0 - patch.shine / GLEAM)
		if patch.left <= WARN:
			_warning(center, patch.left / WARN, pos.x * 7 + pos.y * 13)
	for pos: Vector2i in _pieces:
		draw_set_transform((Vector2(pos) + Vector2.ONE * 0.5) * TILE, 0.0, Vector2.ONE)
		_shatter(_pieces[pos] / BREAK, pos.x * 11 + pos.y * 5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _surface(patch: Patch) -> void:
	var hull := _shapes[patch.mask]
	var uv := patch.uv
	var growth := 1.0 - 0.90 * pow(1.0 - minf(1.0, patch.age / GROW), 3.0)
	if growth < 1.0:
		hull = hull.duplicate()
		uv = uv.duplicate()
		for i in hull.size():
			hull[i] *= growth
			uv[i] = patch.center_uv.lerp(uv[i], growth)
	var strength := smoothstep(0.0, 0.84, patch.left)
	var tint := Color(0.98, 1.0, 1.0, 0.55 + strength * 0.35)
	draw_polygon(hull, PackedColorArray([tint]), uv, Ground.SHEET)
	if growth < 1.0:
		hull.append(hull[0])
		draw_polyline(hull, Color("#e6ffff"), 2.0, true)
		return
	var rim := _rims[patch.mask]
	for i in range(0, rim.size(), 2):
		var a := rim[i]
		var b := rim[i + 1]
		var inward := (a - b).orthogonal().normalized()
		var sunlit := inward.x + inward.y > 0.0
		draw_line(a + inward * 2, b + inward * 2, Color("#1b729db0"), 4.0, true)
		draw_line(a + inward * 3, b + inward * 3, Color("#f5ffff") if sunlit else Color("#8de9ff"), 2.0, true)
		if a.distance_squared_to(b) > 400.0:
			var face := PackedVector2Array([a + inward * 4, a.lerp(b, 0.35) + inward * 7, b + inward * 4])
			draw_colored_polygon(face, Color("#ecffff99") if sunlit else Color("#bbf8ff66"))


func _crystal(center: Vector2, t: float) -> void:
	var radius := 5.0 + 21.0 * (1.0 - pow(1.0 - t, 3.0))
	var alpha := 1.0 - smoothstep(0.25, 1.0, t)
	draw_set_transform(center, 0.29, Vector2.ONE * radius)
	draw_multiline(_flake, Color(0.24, 0.69, 0.92, 0.6 * alpha), 3.6 / radius, true)
	draw_multiline(_flake, Color(0.97, 1.0, 1.0, alpha), 1.8 / radius, true)
	draw_set_transform(center, 0.0, Vector2.ONE)


func _reflection(t: float) -> void:
	var d := lerpf(-32.0, 32.0, t)
	var mid := Vector2.ONE * d
	var reach := Vector2(1, -1) * (31.0 - absf(d) * 0.9)
	var alpha := sin(PI * t)
	draw_line(mid - reach, mid + reach, Color(0.88, 1.0, 1.0, 0.24 * alpha), 9.0, true)
	draw_line(mid - reach * 0.7, mid + reach * 0.9, Color(1.0, 1.0, 1.0, 0.52 * alpha), 2.4, true)


func _warning(center: Vector2, left: float, variant_id: int) -> void:
	var t := 1.0 - left
	var angle := (variant_id % 4) * PI * 0.5
	draw_set_transform(center, angle, Vector2.ONE)
	var crack := PackedVector2Array([Vector2(-35, -19), Vector2(-18, -15), Vector2(-21, -9),
			Vector2(-3, -4), Vector2(-8, 2), Vector2(12, 7), Vector2(10, 13), Vector2(33, 20)])
	var visible_steps := minf(t * 10.0, 7.0)
	var count := mini(6, int(visible_steps))
	var path := crack.slice(0, count + 1)
	if visible_steps > count + 0.001:
		path.append(crack[count].lerp(crack[count + 1], visible_steps - count))
	if t > 0.01:
		draw_polyline(path, Color("#186493e0"), 2.2, true)
		for i in path.size():
			path[i] -= Vector2(0, 1.4)
		draw_polyline(path, Color("#eefeffe8"), 1.2, true)
	if t > 0.39:
		var fork := PackedVector2Array([Vector2(-3, -4), Vector2(3, -18), Vector2(9, -16), Vector2(14, -31)])
		draw_polyline(fork, Color(0.08, 0.36, 0.54, smoothstep(0.39, 0.53, t)), 1.6, true)
	# 光弧放在脚边，随剩余时间缩短，不盖住角色的脸。
	var at := Vector2(24, 23)
	draw_set_transform(center, 0.0, Vector2.ONE)
	var opacity := smoothstep(0.0, 0.12, t)
	draw_circle(at, 10.0, Color(0.03, 0.24, 0.42, 0.62 * opacity), true, -1, true)
	draw_arc(at, 8.0, -PI * 0.5, TAU * left - PI * 0.5, 25,
			Color(1.0, 0.96 - 0.22 * t, 0.94 - 0.58 * t, opacity), 2.4, true)
	draw_set_transform(center + at, 0.3, Vector2.ONE * 4.7)
	draw_multiline(_flake, Color(1.0, 1.0, 1.0, opacity), 0.24, true)


func _shatter(t: float, variant_id: int) -> void:
	var fade := 1.0 - smoothstep(0.32, 1.0, t)
	draw_arc(Vector2.ZERO, 15.0 + 23.0 * t, 0.0, TAU, 25, Color(0.67, 0.95, 1.0, 0.52 * fade), 1.6, true)
	for i in 7:
		var ray := Vector2.from_angle(i * TAU / 7.0 + variant_id * 0.83)
		var p := ray * (9.0 + (16.0 + 3.0 * (i % 3)) * t)
		p.y -= (6.0 + i % 4) * 4.0 * t * (1.0 - t)
		var point := ray.rotated(t * (1.6 if i % 2 == 0 else -1.1)) * (4.5 + i % 3) * (1.0 - 0.62 * t)
		var side := point.orthogonal() * 0.65
		draw_colored_polygon(PackedVector2Array([p + point, p - point + side, p - point - side]),
				Color(0.55, 0.90, 1.0, fade))
		draw_line(p + point, p - point + side, Color(0.96, 1.0, 1.0, fade), 1.2, true)
