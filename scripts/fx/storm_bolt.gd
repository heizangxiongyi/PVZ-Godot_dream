extends Node2D

const Charge := preload("res://scripts/fx/storm_charge.gd")
const PLAYBACK_SPEED := 0.5
const DESCENT := 0.21
const RETURN := 0.065
const FADE := 0.32
# 整条闪电按场景单位生成，覆盖 600 高的战场并在上方预留 60。
# 每行保持相同的折线、分叉间距，镜头只负责裁剪。
const BOLT_HEIGHT := 660.0
const STEPS := 48
# 支线除根部外与主干中心线的最小净距：主干 24px 晕半径 12 + 支线 10px 晕 5，刚好不重叠。
const FORK_CLEAR := 17.0
const FORK_TIP := 7.0

var target: Plant000Base
var polarity: int
var age := 0.0
var path := PackedVector2Array()
var forks: Dictionary[int, PackedVector2Array] = {}


const FLASH_SCALE := 1.0
const IMPACT_FLASH := preload("res://resources/fx/strike_flash.png")
const IMPACT_SPARKS := preload("res://resources/fx/strike_sparks.png")
static var impact_frames: Dictionary[Color, Array] = {}


# 只替换色相，保留原图的饱和度、明度、透明度和尺寸。每种极性仅生成一次。
static func _impact_frames(tint: Color) -> Array:
	if not impact_frames.has(tint):
		var frames: Array[Texture2D] = []
		for source in [IMPACT_FLASH, IMPACT_SPARKS]:
			var img: Image = source.get_image().duplicate()
			for y in img.get_height():
				for x in img.get_width():
					var pixel := img.get_pixel(x, y)
					if pixel.a > 0.0 and pixel.s > 0.0:
						var c := Color.from_hsv(tint.h, pixel.s, pixel.v, pixel.a)
						img.set_pixel(x, y, Color8(c.r8, c.g8, c.b8, pixel.a8))
			frames.append(ImageTexture.create_from_image(img))
		impact_frames[tint] = frames
	return impact_frames[tint]


func _draw_impact(tint: Color) -> void:
	var elapsed := age - DESCENT
	var frames := _impact_frames(tint)
	var fade := smoothstep(RETURN, RETURN + 0.05, elapsed)
	var flash: Texture2D = frames[0]
	var sparks: Texture2D = frames[1]
	if fade > 0.0:
		var alpha := fade * (1.0 - smoothstep(RETURN + 0.06, RETURN + FADE, elapsed))
		draw_texture(sparks, (-sparks.get_size() * 0.5).round(), Color(Color.WHITE, alpha))

	# 火花散开时让白光收拢在落点，遮住主干末端，随回击一起淡出。
	var decay := clampf((elapsed - RETURN) / FADE, 0.0, 1.0)
	var core_scale := lerpf(FLASH_SCALE, 0.42, fade) * (1.0 - 0.25 * decay)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * core_scale)
	draw_texture(flash, (-flash.get_size() * 0.5).round(), Color(Color.WHITE, 1.0 - smoothstep(0.25, 1.0, decay)))
	draw_set_transform(Vector2.ZERO)


func strike(plant: Plant000Base, point: Vector2, sign_value: int) -> void:
	target = plant
	polarity = sign_value
	global_position = point
	z_as_relative = false
	z_index = 3997
	var start := Vector2(randf_range(-115.0, 115.0), -BOLT_HEIGHT)
	var bend := 0.0
	for i in range(STEPS + 1):
		var t := float(i) / STEPS
		bend = bend * 0.78 + randf_range(-21.0, 21.0)
		var p := start.lerp(Vector2.ZERO, t)
		p.x += (bend + randf_range(-8.0, 8.0)) * sin(PI * t)
		path.append(p)
		if i % 6 == 3 and i < STEPS - 4:
			var branch := PackedVector2Array([p])
			var side := -1.0 if randf() < 0.5 else 1.0
			for j in range(6):
				p += Vector2(side * randf_range(3.0, 18.0), randf_range(-4.0, 14.0))
				branch.append(p)
			forks[i] = branch
	# 主干完成后再确定分叉方向，避免根部绕到对侧又穿回来。
	for i in forks.keys():
		var branch := _route_fork(i, forks[i])
		if branch.is_empty():
			forks.erase(i)
		else:
			forks[i] = branch
	queue_redraw()


func _route_fork(index: int, original: PackedVector2Array) -> PackedVector2Array:
	var root := path[index]
	var side := signf(original[1].x - root.x)
	var up := root.direction_to(path[index - 1])
	var down := root.direction_to(path[index + 1])
	for mirror in [1.0, -1.0]:
		var dx: float = side * mirror
		for slope in [original[1].y / 24.0, 0.0, -0.5, 0.6]:
			var dir := Vector2(dx, slope).normalized()
			# 根部必须张开，不能沿相邻主干折回。
			if maxf(dir.dot(up), dir.dot(down)) > 0.78:
				continue
			var start := root + dir * 28.0
			var branch := PackedVector2Array([root, start])
			for k in range(2, original.size()):
				var offset := original[k] - original[1]
				branch.append(start + Vector2(offset.x * mirror, offset.y))
			if _fork_is_clear(branch, index):
				return branch
	return PackedVector2Array()


func _fork_is_clear(branch: PackedVector2Array, index: int) -> bool:
	for m in range(1, path.size()):
		if m == index or m == index + 1:
			continue
		if Geometry2D.segment_intersects_segment(branch[0], branch[1], path[m - 1], path[m]) != null:
			return false
	# 首段在根部与主干相连。之后检查整段净距，包括末端的尖头。
	for k in range(2, branch.size()):
		var a := branch[k - 1]
		var b := branch[k]
		if k == branch.size() - 1:
			b += a.direction_to(b) * FORK_TIP
		for m in range(1, path.size()):
			var p := path[m - 1]
			var q := path[m]
			if q.y < minf(a.y, b.y) - FORK_CLEAR or p.y > maxf(a.y, b.y) + FORK_CLEAR:
				continue
			var pair := Geometry2D.get_closest_points_between_segments(a, b, p, q)
			if pair[0].distance_squared_to(pair[1]) < FORK_CLEAR * FORK_CLEAR:
				return false
	return true


func _process(delta: float) -> void:
	var previous := age
	age += delta * PLAYBACK_SPEED
	if previous < DESCENT and age >= DESCENT:
		if is_instance_valid(target) and not target.is_death and not target.is_queued_for_deletion() \
				and is_instance_valid(target.plant_cell) and target.global_position.distance_to(global_position) < 70.0:
			_apply_strike()
	if age >= DESCENT + RETURN + FADE:
		queue_free()
	else:
		queue_redraw()


func _apply_strike() -> void:
	var mark := target.get_node_or_null("StormCharge") as Charge
	if mark == null:
		mark = Charge.new()
		mark.name = "StormCharge"
		mark.position = Vector2(0, -88)
		target.add_child(mark)
		if target is Plant032MagnetShroom:
			target.demagnetize_by_lightning(mark)
	elif mark.polarity == -polarity:
		mark.discharge()
		return
	mark.refresh(polarity)


# 沿最后一段延伸尖端。白芯先收住，外侧色带再合拢。
func _draw_fork(fork: PackedVector2Array, color: Color, width: float, core: bool) -> void:
	var end := fork[-1]
	var direction := (end - fork[-2]).normalized()
	if direction.is_zero_approx():
		draw_polyline(fork, color, width, true)
		return
	# 光晕和细白芯沿末段消隐，避免尖端出现横向接缝。
	if core or width >= 5.0:
		var points := fork.duplicate()
		points.append(end + direction * (2.5 if core else 7.0))
		var colors := PackedColorArray()
		colors.resize(points.size())
		colors.fill(color)
		colors[-1] = Color(color, 0.0)
		draw_polyline_colors(points, colors, width, true)
		return
	draw_polyline(fork, color, width, true)
	var edge := direction.orthogonal() * (width * 0.5)
	var tip := end + direction * FORK_TIP
	draw_colored_polygon(PackedVector2Array([end + edge, tip, end - edge]), color)


# 每层都从同一组分叉点画出主干和支线，所有色带完成后再贯通白芯。
func _draw_layer(trunk: PackedVector2Array, first: int, last: int, color: Color, width: float, fork_width: float, core: bool = false) -> void:
	if trunk.size() >= 2:
		draw_polyline(trunk, color, width, true)
	for i in forks:
		if first <= i and i <= last:
			_draw_fork(forks[i], color, fork_width, core)


# 在相邻节点之间插值，先导和支线都连续向前伸展。
func _partial_path(points: PackedVector2Array, progress: float) -> PackedVector2Array:
	var last := floori(progress)
	var section := points.slice(0, last + 1)
	if last + 1 < points.size() and progress > last:
		section.append(points[last].lerp(points[last + 1], progress - last))
	return section


func _draw_leader(progress: float, descending: bool = true) -> void:
	if progress <= 0.0:
		return
	var tint := Charge.BLUE if polarity > 0 else Charge.RED
	var leader := _partial_path(path, progress)
	var branches: Array[PackedVector2Array] = []
	for i in forks:
		if i >= progress:
			continue
		var fork: PackedVector2Array = forks[i]
		var growth := clampf((progress - i) / 6.0, 0.0, 1.0) if descending else 1.0
		branches.append(_partial_path(fork, growth * (fork.size() - 1)))

	# 先导比回击暗，亮度集中在向前移动的电尖。
	var widths := [14.0, 7.0, 3.2, 1.1]
	var fork_widths := [6.0, 3.5, 1.6, 0.7]
	var opacity := [0.07, 0.19, 0.83, 0.88]
	for layer in widths.size():
		var col := tint.lerp(Color.WHITE, 0.78) if layer == 3 else tint
		var colors := PackedColorArray()
		for k in leader.size():
			var front := smoothstep(0.0, 1.0, 1.0 - (progress - k) / 7.0) if descending else 0.0
			var energy := 0.70 + 0.09 * sin(k * 1.6 - age * 48.0) + 0.43 * front
			colors.append(Color(col, minf(1.0, opacity[layer] * energy)))
		draw_polyline_colors(leader, colors, widths[layer], true)
		for branch in branches:
			colors.resize(branch.size())
			for k in branch.size():
				var u := float(k) / (branch.size() - 1)
				colors[k] = Color(col, opacity[layer] * 0.78 * (1.0 - u * u))
			draw_polyline_colors(branch, colors, fork_widths[layer], true)
	if descending:
		var head := leader[-1]
		for radius in [12.0, 8.0, 5.0, 3.0]:
			draw_circle(head, radius, Color(tint, 0.55 / radius), true, -1.0, true)
		draw_circle(head, 1.65, Color.WHITE, true, -1.0, true)


func _draw() -> void:
	if path.is_empty():
		return
	var tint := Charge.BLUE if polarity > 0 else Charge.RED
	if age < DESCENT:
		var tip := STEPS * age / DESCENT
		_draw_leader(tip)
		if tip >= STEPS - 5:
			var ground_tip := path[STEPS - 2] * ((tip - STEPS + 5) / 5.0)
			draw_line(Vector2.ZERO, ground_tip, Color(tint, 0.22), 6.0, true)
			draw_line(Vector2.ZERO, ground_tip, tint.lerp(Color.WHITE, 0.5), 1.5, true)
		return

	# 回击到达前保留细先导，分叉与所在主干段同步亮起。
	var rise := clampf((age - DESCENT) / RETURN, 0.0, 1.0)
	var first := mini(STEPS - 1, floori(STEPS * (1.0 - rise)))
	_draw_leader(first, false)
	var arc := path.slice(first)
	var alpha := 1.0 - clampf((age - DESCENT - RETURN) / FADE, 0.0, 1.0)
	_draw_layer(arc, first, STEPS, Color(tint, alpha * 0.16), 24.0, 10.0)
	_draw_layer(arc, first, STEPS, Color(tint, alpha * 0.40), 13.0, 5.5)
	_draw_layer(arc, first, STEPS, Color(tint, alpha), 7.0, 3.0)
	_draw_layer(arc, first, STEPS, Color(Color.WHITE, alpha), 2.8, 1.2, true)
	_draw_impact(tint)
