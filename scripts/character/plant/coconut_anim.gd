extends AnimComponentBase

signal launch
@onready var art := $"../Body/BodyCorrect/ArtRoot"
var rate := 1.0
var firing := false
# 从炮弹离膛开始计时。
@export var rest_seconds := 20.0
var wake_after_cooldown := false
const WAKE_START := 149.0
const WAKE_END := 192.0
var rest_left := 0.0

func _ready():
	animation_origin_speed = 1.0

func can_fire() -> bool:
	return rate > 0.0 and is_processing() and (not firing or art.f >= WAKE_START)

func fire():
	if not can_fire():
		return
	firing = true
	rest_left = 0.0
	art.f = 42.0

func _process(delta):
	var prev: float = art.f
	var frames: float = delta * rate * 24.0
	art.motion_frame += frames
	art.f += frames
	if firing:
		if prev < 56 and art.f >= 56:
			rest_left = rest_seconds
			launch.emit()
		elif prev >= 56:
			rest_left = maxf(0.0, rest_left - delta)
		if art.f >= 56:
			# 探路读条结束才抬头，同时解锁转向和开炮。普通关卡在冷却末段抬头。
			if rest_left <= 0.0:
				firing = false
				art.f = WAKE_START if wake_after_cooldown else 0.0
			elif not wake_after_cooldown and rest_left <= (WAKE_END - WAKE_START) / 24.0:
				art.f = WAKE_END - rest_left * 24.0
			else:
				art.f = minf(art.f, WAKE_START - 1.0)
	if not firing:
		# 待机时避免进入蓄力段，呼吸和眨眼由 motion_frame 驱动。
		if art.f >= WAKE_END:
			art.f = 0.0
		elif art.f < WAKE_START:
			art.f = fmod(art.f, 42.0)
	art.queue_redraw()

func owner_update_speed(value: float):
	rate = value

func update_anim_speed_scale(value: float):
	rate = value

func stop_anim():
	set_process(false)

func resume_anim():
	set_process(true)
