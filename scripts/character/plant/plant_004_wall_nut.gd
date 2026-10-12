extends Plant000Base
class_name Plant004WallNut

@onready var hp_stage_change_component: HpStageChangeComponent = $HpStageChangeComponent

## 佛光脉冲特效
var _buddha_halo: Sprite2D = null
var _gold_rays: Sprite2D = null
var _buddha_timer: Timer = null

func ready_norm_signal_connect():
	super()
	## 连接信号
	hp_component.signal_hp_loss.connect(hp_stage_change_component.judge_body_change)
	## 初始化佛光脉冲
	_init_buddha_halo()

func _init_buddha_halo() -> void:
	_buddha_halo = Sprite2D.new()
	_buddha_halo.texture = load("res://assets/image/particles/buddha_halo1.0.png")
	_buddha_halo.z_index = -1
	_buddha_halo.scale = Vector2(0.1, 0.1)
	_buddha_halo.position = Vector2(0, -40)
	_buddha_halo.modulate = Color(1, 1, 1, 0)
	add_child(_buddha_halo)

	## 金色光线静态层
	_gold_rays = Sprite2D.new()
	_gold_rays.texture = load("res://assets/image/particles/gold_rays.png")
	_gold_rays.z_index = -1
	_gold_rays.scale = Vector2(0.2, 0.2)
	_gold_rays.position = Vector2(0, -40)
	_gold_rays.modulate = Color(1, 1, 1, 1)
	add_child(_gold_rays)
	## 金色光线：缓慢自转（15秒一圈，顺时针）
	var tw_rot := create_tween().set_loops()
	tw_rot.tween_property(_gold_rays, "rotation", TAU, 15.0)
	## 金色光线：呼吸脉冲（scale 0.18~0.22，透明度0.7~1.0，周期3秒）
	var tw_breath := create_tween().set_loops().set_parallel(true)
	tw_breath.tween_property(_gold_rays, "scale", Vector2(0.22, 0.22), 1.5).from(Vector2(0.18, 0.18)).set_ease(Tween.EASE_IN_OUT)
	tw_breath.tween_property(_gold_rays, "scale", Vector2(0.18, 0.18), 1.5).set_ease(Tween.EASE_IN_OUT)
	tw_breath.tween_property(_gold_rays, "modulate:a", 1.0, 1.5).from(0.7).set_ease(Tween.EASE_IN_OUT)
	tw_breath.tween_property(_gold_rays, "modulate:a", 0.7, 1.5).set_ease(Tween.EASE_IN_OUT)

	_buddha_timer = Timer.new()
	_buddha_timer.wait_time = 1.2
	_buddha_timer.autostart = true
	_buddha_timer.timeout.connect(_trigger_buddha_pulse)
	add_child(_buddha_timer)

func _trigger_buddha_pulse() -> void:
	if not is_instance_valid(_buddha_halo):
		return
	var tw := create_tween()
	tw.set_parallel(true)
	## scale: 0.1 → 0.3，0.7秒
	tw.tween_property(_buddha_halo, "scale", Vector2(0.3, 0.3), 0.7).from(Vector2(0.1, 0.1)).set_ease(Tween.EASE_OUT)
	## 透明度: 前0.15秒渐入，中间保持，最后0.15秒渐出
	tw.tween_property(_buddha_halo, "modulate:a", 1.0, 0.15).from(0.0).set_ease(Tween.EASE_IN)
	tw.tween_property(_buddha_halo, "modulate:a", 0.0, 0.15).set_delay(0.55).set_ease(Tween.EASE_OUT)
