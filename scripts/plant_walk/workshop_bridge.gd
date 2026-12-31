extends Node2D
## 浮桥只持有自己的入水演出。即时读档、撤销、重开都不依赖动画回调。
const TILE := 80.0
const SPLASH_TIME := 0.45
var direction: Vector2i
var _deck: Sprite2D
var _cargo: Sprite2D
var _splash: Node2D
var _motion: Tween
var _arrival := 0.0
var _progress := 1.0
var _scale := Vector2.ONE


func place(cell: Vector2i, dir: Vector2i, texture: Texture2D, cargo: Sprite2D, seconds: float) -> void:
	position = (Vector2(cell) + Vector2.ONE * 0.5) * TILE
	z_index = 1
	direction = dir
	_scale = Vector2.ONE * (TILE / texture.get_width())
	_deck = Sprite2D.new()
	_deck.texture = texture
	_deck.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_deck.scale = _scale
	_deck.rotation = PI * 0.5 if dir.y != 0 else 0.0
	add_child(_deck)
	if cargo == null:
		return
	_cargo = cargo
	_cargo.reparent(self,false)
	_cargo.z_as_relative = false
	_cargo.z_index = 3 + cell.y * 2
	if seconds <= 0.0 or not is_inside_tree():
		settle()
		return
	_splash = Node2D.new()
	_splash.draw.connect(_droplets)
	add_child(_splash)
	_arrival = seconds * 0.82
	_advance(0.0)
	_motion = create_tween()
	var duration := _arrival + SPLASH_TIME
	_motion.tween_method(_advance,0.0,duration,duration)
	_motion.tween_callback(_finish_motion)


func _finish_motion() -> void:
	_motion = null
	settle()


func settle() -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_motion = null
	if is_instance_valid(_cargo):
		_cargo.free()
	if is_instance_valid(_splash):
		_splash.free()
	_progress = 1.0
	_deck.show()
	_deck.position = Vector2.ZERO
	_deck.scale = _scale
	queue_redraw()


func _advance(elapsed: float) -> void:
	if elapsed < _arrival:
		_deck.hide()
		var travel := elapsed / _arrival
		var sink := smoothstep(0.68,1.0,travel)
		_cargo.position = Vector2(direction) * TILE * (travel - 1.0) + Vector2.DOWN * sink * 7
		_cargo.scale = _scale * Vector2(1.0 + sink * 0.06,1.0 - sink * 0.24)
		_progress = 0.0
		return
	if is_instance_valid(_cargo):
		_cargo.free()
	_progress = clampf((elapsed - _arrival) / SPLASH_TIME,0.0,1.0)
	_deck.show()
	# 入水下沉，木板铺开后轻轻浮回水面。
	var bounce := exp(-5.0 * _progress) * cos(_progress * 4.0 * PI)
	_deck.position.y = 8.0 * bounce
	_deck.scale = _scale * Vector2(1.0 - bounce * 0.26,1.0 + bounce * 0.08)
	queue_redraw()
	_splash.queue_redraw()


func _draw() -> void:
	if not _deck.visible:
		return
	draw_set_transform(Vector2(1,5),_deck.rotation, Vector2.ONE)
	draw_rect(Rect2(-39,-31,78,64), Color("#04214e80"))
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
	if _progress >= 1.0:
		return
	for delay: float in [0.0,0.18]:
		var t: float = (_progress - delay) / (1.0 - delay)
		if t < 0.0:
			continue
		draw_set_transform(Vector2.ZERO,0.0,Vector2(1,0.82))
		var radius := lerpf(32,75,sqrt(t))
		draw_arc(Vector2.ZERO,radius,0.0,TAU,40,Color(0.67,0.97,1.0,0.9*(1.0-t)),3.0-t*2.0,true)
	draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)


func _droplets() -> void:
	if not _deck.visible:
		return
	# 固定分布的小水珠沿短抛物线落下。结束后释放整个绘制节点。
	for i in 12:
		var t := _progress * (1.0+float(i%3)*0.13)
		if t >= 1.0:
			continue
		var ray := Vector2.from_angle(float(i)*TAU/12.0 + 0.14)
		var offset := ray * (28.0 + t * (20.0 + 6.0*(i%4)))
		offset.y -= (20.0 + (i%3)*8.0) * 4.0*t*(1.0-t)
		var radius := (2.5 + i%3)*(1.0-t*t)
		_splash.draw_circle(offset,radius,Color("#5dd5ff"))
		_splash.draw_circle(offset-Vector2.ONE*radius*0.26,radius*0.55,Color("#f6ffff"))
