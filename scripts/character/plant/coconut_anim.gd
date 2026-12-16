extends AnimComponentBase

signal launch
@onready var art := $"../Body/BodyCorrect/ArtRoot"
var rate := 1.0
var firing := false
# 从炮弹离膛开始计时。
const REST_SECONDS := 20.0
var rest_left := 0.0

func _ready():
	animation_origin_speed = 1.0

func fire():
	if firing or rate <= 0.0 or not is_processing():
		return
	firing = true
	art.f = 42.0

func _process(delta):
	var prev: float = art.f
	var frames: float = delta * rate * 24.0
	art.motion_frame += frames
	art.f += frames
	if firing:
		if prev < 56 and art.f >= 56:
			rest_left = REST_SECONDS
			launch.emit()
		elif prev >= 56:
			rest_left = maxf(0.0, rest_left - delta)
		if art.f >= 56:
			# 保持低头休息，最后 43 帧抬头，充能结束即可再次点击。
			if rest_left <= 0.0:
				firing = false
				art.f = 0.0
			elif rest_left <= 43.0 / 24.0:
				art.f = 192.0 - rest_left * 24.0
			else:
				art.f = minf(art.f, 148.0)
	if not firing:
		# 待机时避免进入蓄力段，呼吸和眨眼由 motion_frame 驱动。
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
