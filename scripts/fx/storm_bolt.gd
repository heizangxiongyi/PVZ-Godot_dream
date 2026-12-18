extends Node2D

const Charge := preload("res://scripts/fx/storm_charge.gd")
const DESCENT := 0.21
const RETURN := 0.065
const FADE := 0.32
const STEPS := 42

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
	queue_redraw()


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


func _draw() -> void:
	if path.is_empty():
		return
	var tint := Charge.BLUE if polarity > 0 else Charge.RED
	var tip := mini(STEPS, floori(STEPS * age / DESCENT))
	var alpha := 1.0 - clampf((age - DESCENT - RETURN) / FADE, 0.0, 1.0)
	if tip > 0:
		var leader := path.slice(0, tip + 1)
		draw_polyline(leader, Color(tint, 0.22 * alpha), 5.0, true)
		draw_polyline(leader, Color(tint, 0.85 * alpha), 1.7, true)
	for i in forks:
		if i <= tip:
			draw_polyline(forks[i], Color(tint, 0.65 * alpha), 1.5, true)
	if age < DESCENT:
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
