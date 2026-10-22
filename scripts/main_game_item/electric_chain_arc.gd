@tool
extends Node2D
class_name ElectricChainArc

@onready var chain_line: Line2D = get_node_or_null("ChainLine") as Line2D

## 电弧从 A 划到 B 的时间（秒）
@export var draw_time := 0.12
## 电弧画完后停留的时间（秒）
@export var hold_time := 0.1
## 电弧淡出时间（秒）
@export var fade_time := 0.15

## 僵尸锚点在脚底，视觉中心在肚脐附近；两端都往上抬这个偏移
@export var anchor_offset := Vector2(0, -42)

func _ready() -> void:
	if Engine.is_editor_hint():
		var arc := _get_arc_sprite()
		if arc is AnimatedSprite2D:
			arc.play("default")
		return
	# 保底：无论补间是否异常，电弧最多存活这些时间后强制消失
	var safety_tween := create_tween()
	safety_tween.tween_interval(draw_time + hold_time + fade_time + 0.2)
	safety_tween.tween_callback(queue_free)

## [param absolute_z] 绝对层级。默认 -1 = 用行内层级（子弹层 +45，电系豌豆原有表现）；
## 传 >=0 时会覆盖成该绝对值并关闭相对继承。
## 脉冲黄桃传 4000，让电弧和它的电爆一起落在全局爆炸层（Bombs 的层级）
func setup(from_pos: Vector2, to_pos: Vector2, display_lane: int,
		absolute_z: int = -1) -> void:
	from_pos += anchor_offset
	to_pos += anchor_offset
	global_position = from_pos
	if absolute_z >= 0:
		## 绝对层级必须关掉相对继承：挂到带 z 的父节点下会被叠加，
		## 超过 4096 会静默归 0，直接掉到最底层
		z_index = absolute_z
		z_as_relative = false
	else:
		z_index = display_lane * 50 + 45
		z_as_relative = true
	var offset := to_pos - from_pos
	var arc := _get_arc_sprite()
	if arc != null:
		_play_arc_bolt(arc, offset)
		return
	if is_instance_valid(chain_line):
		_play_line(offset)
		return
	# 既没有电弧也没有旧线条时，直接销毁，避免残留
	queue_free()

## 找场景里的电弧贴图节点（Sprite2D 或 AnimatedSprite2D）
func _get_arc_sprite() -> CanvasItem:
	for child in get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			return child
	return null

func _play_arc_bolt(arc: CanvasItem, offset: Vector2) -> void:
	var tex_width := _get_sprite_width(arc)
	if tex_width <= 0.0 or offset.length() <= 1.0:
		queue_free()
		return
	rotation = offset.angle()
	var length_scale := clampf(offset.length() / tex_width, 0.25, 3.0)
	if arc is AnimatedSprite2D:
		arc.play("default")
	# 左端锚在 A 圆心，从 0 长到满长，做出“从 A 划到 B”的效果
	arc.position = Vector2.ZERO
	arc.scale = Vector2.ZERO
	var tween := create_tween()
	tween.tween_method(func(p: float) -> void:
		arc.position = Vector2(offset.length() * 0.5 * p, 0.0)
		arc.scale = Vector2(length_scale * p, length_scale * p),
		0.0, 1.0, draw_time)
	tween.tween_interval(hold_time)
	tween.tween_property(arc, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)

func _get_sprite_width(arc: CanvasItem) -> float:
	if arc is Sprite2D:
		var texture: Texture2D = (arc as Sprite2D).texture
		return texture.get_width() if texture != null else 0.0
	if arc is AnimatedSprite2D:
		var anim := arc as AnimatedSprite2D
		var frames: SpriteFrames = anim.sprite_frames
		if frames == null:
			return 0.0
		var anim_name := anim.animation
		if not frames.has_animation(anim_name):
			var names := frames.get_animation_names()
			anim_name = names[0] if names.size() > 0 else &""
		var texture: Texture2D = frames.get_frame_texture(anim_name, 0)
		return texture.get_width() if texture != null else 0.0
	return 0.0

func _play_line(offset: Vector2) -> void:
	chain_line.points = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	var tween := create_tween()
	tween.tween_method(func(end: Vector2) -> void:
		chain_line.points = PackedVector2Array([Vector2.ZERO, end]),
		Vector2.ZERO, offset, draw_time)
	tween.tween_interval(hold_time)
	tween.tween_property(chain_line, "modulate:a", 0.0, fade_time)
	tween.tween_callback(queue_free)
