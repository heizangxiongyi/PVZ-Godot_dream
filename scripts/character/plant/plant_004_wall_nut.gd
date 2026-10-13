extends Plant000Base
class_name Plant004WallNut

@onready var hp_stage_change_component: HpStageChangeComponent = $HpStageChangeComponent

## 佛光脉冲特效
var _buddha_base: Sprite2D = null
var _buddha_halo: Sprite2D = null
var _gold_rays: Sprite2D = null
var _buddha_timer: Timer = null
var _gold_rot_tween: Tween = null

func _process(delta: float) -> void:
	## 常驻佛光和窄环脉冲都手动自转（15秒一圈，顺时针），避免tween被GC
	if is_instance_valid(_buddha_base):
		_buddha_base.rotation += TAU / 15.0 * delta
	if is_instance_valid(_buddha_halo):
		_buddha_halo.rotation += TAU / 15.0 * delta

func ready_norm_signal_connect():
	super()
	## 连接信号
	hp_component.signal_hp_loss.connect(hp_stage_change_component.judge_body_change)
	## 初始化佛光脉冲
	_init_buddha_halo()

func _init_buddha_halo() -> void:
	## 脉冲彩虹光环（窄环版，最底层）
	_buddha_halo = Sprite2D.new()
	_buddha_halo.texture = load("res://assets/image/particles/buddha_halo_narrow.png")
	_buddha_halo.z_index = -1
	_buddha_halo.scale = Vector2(0.18, 0.18)
	_buddha_halo.position = Vector2(0, -40)
	_buddha_halo.modulate = Color(1, 1, 1, 0)
	add_child(_buddha_halo)

	## 常驻底层佛光（原版斑驳条带，中间层）
	_buddha_base = Sprite2D.new()
	_buddha_base.texture = load("res://assets/image/particles/buddha_halo1.0.png")
	_buddha_base.z_index = -1
	_buddha_base.scale = Vector2(0.18, 0.18)
	_buddha_base.position = Vector2(0, -40)
	_buddha_base.modulate = Color(1, 1, 1, 1)
	add_child(_buddha_base)

	## 金色光线静态层
	_gold_rays = Sprite2D.new()
	_gold_rays.texture = load("res://assets/image/particles/gold_rays.png")
	_gold_rays.z_index = -1
	_gold_rays.scale = Vector2(0.17, 0.17)
	_gold_rays.position = Vector2(0, -30)
	_gold_rays.modulate = Color(1, 1, 1, 1)
	add_child(_gold_rays)
	## 金色光线：缓慢自转（15秒一圈，顺时针），存成员变量防GC
	_gold_rot_tween = create_tween().set_loops()
	_gold_rot_tween.tween_property(_gold_rays, "rotation", TAU, 15.0).from(0.0)

	_buddha_timer = Timer.new()
	_buddha_timer.wait_time = 1.2
	_buddha_timer.autostart = true
	_buddha_timer.timeout.connect(_trigger_buddha_pulse)
	add_child(_buddha_timer)
	## 种下即刻触发第一次彩虹脉冲
	call_deferred("_trigger_buddha_pulse")

func _trigger_buddha_pulse() -> void:
	if not is_instance_valid(_buddha_halo):
		return
	var tw := create_tween()
	tw.set_parallel(true)
	## scale: 0.18 → 0.28，0.7秒
	tw.tween_property(_buddha_halo, "scale", Vector2(0.28, 0.28), 0.7).from(Vector2(0.18, 0.18)).set_ease(Tween.EASE_OUT)
	## 透明度: 前0.15秒渐入到0.8，中间保持，最后0.3秒渐出到0
	tw.tween_property(_buddha_halo, "modulate:a", 0.8, 0.15).from(0.0).set_ease(Tween.EASE_IN)
	tw.tween_property(_buddha_halo, "modulate:a", 0.0, 0.3).set_delay(0.4).set_ease(Tween.EASE_OUT)
	## 金色光线同步：彩虹扩张瞬间亮到原贴图透明度(1.0)，然后0.7秒内渐暗到0.9
	if is_instance_valid(_gold_rays):
		tw.tween_property(_gold_rays, "modulate:a", 1.0, 0.05).from(_gold_rays.modulate.a).set_ease(Tween.EASE_OUT)
		tw.tween_property(_gold_rays, "modulate:a", 0.9, 0.7).set_delay(0.05).set_ease(Tween.EASE_IN)
	## 常驻佛光同步：和金色光线相同参数
	if is_instance_valid(_buddha_base):
		tw.tween_property(_buddha_base, "modulate:a", 1.0, 0.05).from(_buddha_base.modulate.a).set_ease(Tween.EASE_OUT)
		tw.tween_property(_buddha_base, "modulate:a", 0.9, 0.7).set_delay(0.05).set_ease(Tween.EASE_IN)
