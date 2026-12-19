extends Node2D

const Charge := preload("res://scripts/fx/storm_charge.gd")
const DESCENT := 0.21
const RETURN := 0.065
const FADE := 0.32
const STEPS := 42
# 支线除根部外与主干中心线的最小净距：主干 24px 晕半径 12 + 支线 10px 晕 5，刚好不重叠。
const FORK_CLEAR := 17.0
const ROOT_FADE_LEN := 14.0

var target: Plant000Base
var polarity: int
var age := 0.0
var path := PackedVector2Array()
var forks: Dictionary[int, PackedVector2Array] = {}


func strike(plant: Plant000Base, point: Vector2, sign_value: int) -> void:
	target = plant
	polarity = sign_value
	global_position = point
	z_as_relative = false
	z_index = 3997
	var height := maxf(260.0, get_global_transform_with_canvas().origin.y / get_canvas_transform().get_scale().y + 60.0)
	var start := Vector2(randf_range(-115.0, 115.0), -height)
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
	# 主干路径完整后再处理支线：根部以外全程推离主干，任何一段都不许贴进主干净距内。
	for i in forks:
		forks[i] = _push_off_trunk(forks[i])
	queue_redraw()


func _closest_on_trunk(q: Vector2) -> Array:
	# 返回 [主干折线上最近点, 该段单位切线]
	var best := INF
	var bp := q
	var bt := Vector2.RIGHT
	for m in range(1, path.size()):
		var a := path[m - 1]
		var ab := path[m] - a
		var t := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var c := a + ab * t
		var d := q.distance_squared_to(c)
		if d < best:
			best = d
			bp = c
			bt = ab.normalized()
	return [bp, bt]


func _push_off_trunk(fork: PackedVector2Array) -> PackedVector2Array:
	# 支线任何一段离主干过近（不只是根部）就沿外推方向推开，保持整条支线连续，不剪切、不留碎段。
	var out := PackedVector2Array([fork[0]])
	var offset := Vector2.ZERO
	var hint := Vector2.ZERO
	for k in range(1, fork.size()):
		var v := fork[k] + offset
		for attempt in 14:
			var hit := _closest_on_trunk(v)
			var c: Vector2 = hit[0]
			var tan: Vector2 = hit[1]
			var d := v - c
			var dist := d.length()
			if dist >= FORK_CLEAR:
				hint = d / dist
				break
			var dir: Vector2
			if dist > 0.001:
				dir = d / dist
			else:
				var n := Vector2(-tan.y, tan.x)
				dir = n if hint == Vector2.ZERO or hint.dot(n) >= 0.0 else -n
			var push := dir * (FORK_CLEAR - dist)
			offset += push
			v += push
			hint = dir
		out.append(v)
	return out


func _process(delta: float) -> void:
	var previous := age
	age += delta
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


func _root_fade_colors(fork: PackedVector2Array, col: Color, a: float) -> PackedColorArray:
	# 支线根部不闭口：离根部越近 alpha 越低，平滑融进主干，不露出自己的端头。
	var out := PackedColorArray()
	out.resize(fork.size())
	var dist := 0.0
	for k in fork.size():
		if k > 0:
			dist += fork[k].distance_to(fork[k - 1])
		out[k] = Color(col.r, col.g, col.b, a * clampf(dist / ROOT_FADE_LEN, 0.0, 1.0))
	return out


func _draw_fork(fork: PackedVector2Array, tint: Color, alpha: float) -> void:
	# 分叉与主干同阶段同亮度，只是尺寸收小一号；根部渐显，接口与主干融合。
	if age < DESCENT:
		draw_polyline_colors(fork, _root_fade_colors(fork, tint, 0.22 * alpha), 5.0, true)
		draw_polyline_colors(fork, _root_fade_colors(fork, tint, 0.85 * alpha), 1.7, true)
		return
	draw_polyline_colors(fork, _root_fade_colors(fork, tint, 0.16 * alpha), 10.0, true)
	draw_polyline_colors(fork, _root_fade_colors(fork, tint, 0.40 * alpha), 5.5, true)
	draw_polyline_colors(fork, _root_fade_colors(fork, tint, alpha), 3.0, true)
	draw_polyline_colors(fork, _root_fade_colors(fork, Color.WHITE, alpha), 1.2, true)


func _draw() -> void:
	if path.is_empty():
		return
	var tint := Charge.BLUE if polarity > 0 else Charge.RED
	var tip := mini(STEPS, floori(STEPS * age / DESCENT))
	var alpha := 1.0 - clampf((age - DESCENT - RETURN) / FADE, 0.0, 1.0)
	# 支线总是先画、主干后画。
	for i in forks:
		if i <= tip:
			_draw_fork(forks[i], tint, alpha)
	if age < DESCENT:
		if tip > 0:
			var leader := path.slice(0, tip + 1)
			draw_polyline(leader, Color(tint, 0.22 * alpha), 5.0, true)
			draw_polyline(leader, Color(tint, 0.85 * alpha), 1.7, true)
		# 最后阶段从地面迎接先导。
		if tip >= STEPS - 5:
			draw_line(Vector2.ZERO, path[STEPS - 2] * ((tip - STEPS + 5) / 5.0), tint, 2.0, true)
		return
	var rise := clampf((age - DESCENT) / RETURN, 0.0, 1.0)
	var arc := path.slice(mini(STEPS - 1, floori(STEPS * (1.0 - rise))))
	draw_polyline(arc, Color(tint, alpha * 0.16), 24.0, true)
	draw_polyline(arc, Color(tint, alpha * 0.40), 13.0, true)
	draw_polyline(arc, Color(tint, alpha), 7.0, true)
	draw_polyline(arc, Color(Color.WHITE, alpha), 2.8, true)
	draw_circle(Vector2.ZERO, 24.0 * alpha, Color(tint, 0.35 * alpha))
	draw_arc(Vector2.ZERO, 8.0 + 32.0 * (1.0 - alpha), 0, TAU, 36, Color(tint, alpha), 3.0, true)
