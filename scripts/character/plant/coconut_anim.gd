extends AnimComponentBase

signal launch
@onready var art := $"../Body/BodyCorrect/ArtRoot"
var rate := 1.0
var firing := false

func _ready():
	animation_origin_speed = 1.0

func fire():
	if firing and art.f < 56:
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
			launch.emit()
		if art.f >= 192:
			firing = false
			art.f -= 192.0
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
