extends Node2D
class_name BuddhaHaloComponent
## 佛光特效组件
## 用法：挂到任意 Node2D 上即可自动显示三层佛光（窄环脉冲 + 常驻原版 + 金色光线）
## 所有参数可在 Inspector 中调整

## === 可配置参数 ===
@export var offset: Vector2 = Vector2(0, -40)              ## 佛光整体位置偏移
@export var base_scale: float = 0.18                       ## 常驻原版佛光大小
@export var pulse_scale_min: float = 0.18                  ## 窄环脉冲起始大小
@export var pulse_scale_max: float = 0.28                  ## 窄环脉冲最大大小
@export var rays_scale: float = 0.17                       ## 金色光线大小
@export var rays_offset_y: float = 10.0                    ## 金色光线相对偏移（往下）
@export var rotation_period: float = 15.0                  ## 自转周期（秒/圈），顺时针
@export var pulse_interval: float = 1.2                    ## 脉冲间隔（秒）
@export var pulse_duration: float = 0.7                    ## 单次脉冲时长（秒）
@export var pulse_peak_alpha: float = 0.8                  ## 窄环脉冲峰值透明度
@export var pulse_hold_ratio: float = 0.0                  ## 峰值保持比例（0=升满即淡出；0.45=保持到扩张后期才淡出）
@export var layers_min_alpha: float = 0.9                   ## 常驻层/光线最低透明度
@export var layer_brightness: float = 1.0                  ## 两层彩虹的亮度增益（>1 更艳；贴图缩小后颜色会被稀释，靠它补）
@export var halo_z_index: int = -1                         ## 佛光层级（-1=在宿主背后）

## === 内部节点 ===
var _buddha_halo: Sprite2D = null   ## 窄环脉冲（最底层）
var _buddha_base: Sprite2D = null   ## 常驻原版（中间层）
var _gold_rays: Sprite2D = null     ## 金色光线（最上层）
var _pulse_timer: Timer = null
var _pulse_tween: Tween = null
var _gold_rot_tween: Tween = null

## 贴图路径常量
const TEX_HALO_NARROW: String = "res://assets/image/particles/buddha_halo_narrow.png"
const TEX_HALO_BASE: String = "res://assets/image/particles/buddha_halo1.0.png"
const TEX_GOLD_RAYS: String = "res://assets/image/particles/gold_rays.png"

func _ready() -> void:
	_init_layers()

func _init_layers() -> void:
	var bright: float = maxf(layer_brightness, 0.01)
	## 窄环脉冲（最底层）
	_buddha_halo = Sprite2D.new()
	_buddha_halo.texture = load(TEX_HALO_NARROW)
	_buddha_halo.z_index = halo_z_index
	_buddha_halo.scale = Vector2(pulse_scale_min, pulse_scale_min)
	_buddha_halo.position = offset
	_buddha_halo.modulate = Color(bright, bright, bright, 0)
	add_child(_buddha_halo)

	## 常驻原版（中间层）
	_buddha_base = Sprite2D.new()
	_buddha_base.texture = load(TEX_HALO_BASE)
	_buddha_base.z_index = halo_z_index
	_buddha_base.scale = Vector2(base_scale, base_scale)
	_buddha_base.position = offset
	_buddha_base.modulate = Color(bright, bright, bright, 1)
	add_child(_buddha_base)

	## 金色光线（最上层）
	_gold_rays = Sprite2D.new()
	_gold_rays.texture = load(TEX_GOLD_RAYS)
	_gold_rays.z_index = halo_z_index
	_gold_rays.scale = Vector2(rays_scale, rays_scale)
	_gold_rays.position = offset + Vector2(0, rays_offset_y)
	_gold_rays.modulate = Color(1, 1, 1, 1)
	add_child(_gold_rays)

	## 金色光线自转（tween，存成员变量防GC）
	_gold_rot_tween = create_tween().set_loops()
	_gold_rot_tween.tween_property(_gold_rays, "rotation", TAU, rotation_period).from(0.0)

	## 脉冲定时器
	_pulse_timer = Timer.new()
	_pulse_timer.wait_time = pulse_interval
	_pulse_timer.autostart = true
	_pulse_timer.timeout.connect(_trigger_pulse)
	add_child(_pulse_timer)

	## 种下即刻触发第一次脉冲
	call_deferred("_trigger_pulse")

func _process(delta: float) -> void:
	## 常驻原版和窄环手动自转（_process 最可靠，不会被GC）
	var rot_speed: float = TAU / rotation_period * delta
	if is_instance_valid(_buddha_base):
		_buddha_base.rotation += rot_speed
	if is_instance_valid(_buddha_halo):
		_buddha_halo.rotation += rot_speed

func _trigger_pulse() -> void:
	if not is_instance_valid(_buddha_halo):
		return
	## 🔴 必须先把上一批杀掉：两批 tween 同时改 scale / modulate:a 会互相抢写，
	## 表现为光环「缩回去一截又接着扩」，看着像第二次第三次比第一次快、还没播完。
	## 每批 tween 的实际长度是 0.05 + pulse_duration（金色光线那条），
	## 留的余量只有 interval - duration，帧一抖动就会真的叠上。
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = create_tween()
	var tw := _pulse_tween
	tw.set_parallel(true)

	## 窄环脉冲：scale 扩张 + 透明度 0→peak→0
	tw.tween_property(_buddha_halo, "scale",
		Vector2(pulse_scale_max, pulse_scale_max), pulse_duration
	).from(Vector2(pulse_scale_min, pulse_scale_min)).set_ease(Tween.EASE_OUT)
	tw.tween_property(_buddha_halo, "modulate:a",
		pulse_peak_alpha, 0.15
	).from(0.0).set_ease(Tween.EASE_IN)
	## 淡出起点：默认 0.3 秒的淡出、跟着峰值走（旧行为）。
	## pulse_hold_ratio > 0 时把淡出推迟到扩张后期，让「环推到最外」和「最亮」
	## 落在同一时刻——否则环还在球体内时最亮，等推到球外已经淡得看不见了。
	var fade_dur: float = 0.3
	var fade_delay: float = pulse_duration - 0.3
	if pulse_hold_ratio > 0.0:
		var hold: float = pulse_duration * clampf(pulse_hold_ratio, 0.0, 0.9)
		fade_dur = maxf(pulse_duration - 0.15 - hold, 0.06)
		fade_delay = 0.15 + hold
	tw.tween_property(_buddha_halo, "modulate:a",
		0.0, fade_dur
	).set_delay(fade_delay).set_ease(Tween.EASE_OUT)

	## 常驻层/金光的回落时长不能越过下一次脉冲（它前面还有个 0.05 的起亮）：
	## 一旦被 kill 在中途，亮度就永远回不到 layers_min_alpha，整组佛光会一直偏亮。
	var decay_dur: float = minf(pulse_duration, maxf(pulse_interval - 0.05, 0.05))

	## 金色光线同步：瞬间亮到1.0，然后渐暗到 layers_min_alpha
	if is_instance_valid(_gold_rays):
		tw.tween_property(_gold_rays, "modulate:a",
			1.0, 0.05
		).from(_gold_rays.modulate.a).set_ease(Tween.EASE_OUT)
		tw.tween_property(_gold_rays, "modulate:a",
			layers_min_alpha, decay_dur
		).set_delay(0.05).set_ease(Tween.EASE_IN)

	## 常驻原版同步：和金色光线相同参数
	if is_instance_valid(_buddha_base):
		tw.tween_property(_buddha_base, "modulate:a",
			1.0, 0.05
		).from(_buddha_base.modulate.a).set_ease(Tween.EASE_OUT)
		tw.tween_property(_buddha_base, "modulate:a",
			layers_min_alpha, decay_dur
		).set_delay(0.05).set_ease(Tween.EASE_IN)
