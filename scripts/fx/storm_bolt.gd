extends Node2D

const Charge := preload("res://scripts/fx/storm_charge.gd")
const DESCENT := 0.21
const RETURN := 0.065
const FADE := 0.32
const STEPS := 42
# 支线除根部外与主干中心线的最小净距：主干 24px 晕半径 12 + 支线 10px 晕 5，刚好不重叠。
const FORK_CLEAR := 17.0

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
	var tip := end + direction * 7.0
	draw_colored_polygon(PackedVector2Array([end + edge, tip, end - edge]), color)


# 每层都从同一组分叉点画出主干和支线，所有色带完成后再贯通白芯。
func _draw_layer(trunk: PackedVector2Array, first: int, last: int, color: Color, width: float, fork_width: float, core: bool = false) -> void:
	if trunk.size() >= 2:
		draw_polyline(trunk, color, width, true)
	for i in forks:
		if first <= i and i <= last:
			_draw_fork(forks[i], color, fork_width, core)


func _draw_leader(last: int, include_tip: bool = true) -> void:
	if last <= 0:
		return
	var last_fork := last if include_tip else last - 1
	var leader := path.slice(0, last + 1)
	var tint := Charge.BLUE if polarity > 0 else Charge.RED
	_draw_layer(leader, 0, last_fork, Color(tint, 0.22), 5.0, 5.0)
	_draw_layer(leader, 0, last_fork, Color(tint, 0.85), 1.7, 1.7)


func _draw() -> void:
	if path.is_empty():
		return
	var tint := Charge.BLUE if polarity > 0 else Charge.RED
	if age < DESCENT:
		var tip := mini(STEPS, floori(STEPS * age / DESCENT))
		_draw_leader(tip)
		if tip >= STEPS - 5:
			draw_line(Vector2.ZERO, path[STEPS - 2] * ((tip - STEPS + 5) / 5.0), tint, 2.0, true)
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
	draw_circle(Vector2.ZERO, 24.0 * alpha, Color(tint, 0.35 * alpha))
	draw_arc(Vector2.ZERO, 8.0 + 32.0 * (1.0 - alpha), 0, TAU, 36, Color(tint, alpha), 3.0, true)
