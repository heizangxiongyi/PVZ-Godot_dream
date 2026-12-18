extends Node2D

const BLUE := Color("#298aff")
const RED := Color("#ff394d")

signal discharged

## 普通植物的电荷不会自然消散，磁力菇会单独设置消散时间。
var lifetime := INF
var polarity := 1
var on_projectile := false
var age := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 3998


func refresh(value: int) -> void:
	polarity = value
	age = 0.0
	queue_redraw()


func discharge() -> void:
	polarity = 0
	queue_free()
	# 立即腾出 StormCharge，确保同一帧的后续落雷也能重新充电。
	get_parent().remove_child(self)
	discharged.emit()


func _process(delta: float) -> void:
	age += delta
	if not on_projectile and (age >= lifetime or get_parent().is_death):
		discharge()
		return
	modulate.a = 0.72 + 0.28 * cos(age * 12.0)


func _draw() -> void:
	var tint := BLUE if polarity > 0 else RED
	var radius := 4.5 if on_projectile else 8.0
	var weight := 2.5 if on_projectile else 4.0
	draw_circle(Vector2.ZERO, radius + 4.0, Color(tint, 0.22))
	for layer in 3:
		var stroke := weight + 3.0 if layer == 0 else (weight + 1.3 if layer == 1 else weight)
		var ink := Color("#13213c") if layer == 0 else (Color.WHITE if layer == 1 else tint)
		draw_line(Vector2.LEFT * radius, Vector2.RIGHT * radius, ink, stroke, true)
		if polarity > 0:
			draw_line(Vector2.UP * radius, Vector2.DOWN * radius, ink, stroke, true)
