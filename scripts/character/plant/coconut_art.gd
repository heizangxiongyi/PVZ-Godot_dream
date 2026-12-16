@tool
extends Node2D
## HTML 预览的局部坐标，卡面和场内共用同一个姿势。
const NOD_FRAMES := 48.0
const NODS_PER_BLINK := 3
const WHEEL_SCALE := 1.08
const PARTS := preload("res://assets/reanim/椰子加农炮/parts.tres")
const FUSE := [Vector2(9,2), Vector2(5,9), Vector2(3.5,15), Vector2(4,20),
	Vector2(7,24), Vector2(13,27), Vector2(20,28), Vector2(29,28.5),
	Vector2(35,30), Vector2(41,34), Vector2(45,40), Vector2(46.5,47),
	Vector2(46,54), Vector2(44,61)]
# 原图去除透明留白后的区域，映射回原炮筒中心 (51, -36) 和尺寸。
const BODY_REGION := Rect2(0, 15, 128, 97)
const BODY_RECT := Rect2(-19.5, -87.5, 141, 103)
# 呼吸、引线和火花的周期各不相同，不跟随攻击时间轴跳帧。
var motion_frame := 0.0
var f := 0.0

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func part(parent: Transform2D, key: StringName, x: float, y: float, frame := 0,
		size := 1.0, angle := 0.0, tint := Color.WHITE):
	var tex := PARTS.get_frame_texture(key, frame % PARTS.get_frame_count(key))
	draw_set_transform_matrix(parent * Transform2D(angle, Vector2.ONE * size, 0, Vector2(x,y)))
	draw_texture(tex, -tex.get_size()/2, tint)

func idle_eye_frame() -> int:
	if f >= 42.0:
		return 0
	# 正弦波的第一个峰值在第 12 帧，第三次低头在第 108 帧。
	# 第一次眨眼对齐低头峰值，随后播完原有的第二次眨眼。
	var cycle := fmod(motion_frame, NOD_FRAMES * NODS_PER_BLINK)
	var peak := NOD_FRAMES * (NODS_PER_BLINK - 0.75)
	var frame := floori(cycle - peak) + 3
	return frame if frame >= 0 and frame < PARTS.get_frame_count(&"eye") else 0

func _draw():
	var phase := TAU * motion_frame / NOD_FRAMES
	var breath := sin(phase)
	var charge := smoothstep(42,55,f)*(1-smoothstep(56,60,f))
	var kick := smoothstep(56,58,f)*(1-smoothstep(58,70,f))
	var rest := smoothstep(63,85,f)*(1-smoothstep(149,170,f))
	var roll := smoothstep(56,60,f)*(1-smoothstep(60,78,f))
	var angle := -0.34 + 0.036*breath*(1-rest) + 0.32*charge - 0.19*kick + 0.5*rest - 0.105*sin(PI*smoothstep(159,179,f))
	var base := Transform2D(0, Vector2(-24*roll,0))
	var barrel := base * Transform2D(angle, Vector2(1-0.09*kick+0.035*charge,1+0.06*kick-0.05*charge),0,
		Vector2(-8*kick-4*charge,-2+breath*2.2*(1-rest)-rest*9))
	# 轮子前 10 帧是静止姿势，出膛时直接从叶片上翘的第 10 帧开始。
	var wheel := mini(int(f) - 56 + 10, 23) if f >= 56 else 0
	part(base,"wheel",61,-19,wheel,0.91 * WHEEL_SCALE,0,Color(0.69,0.69,0.69))
	var opening := 1.0 if f < 56 else smoothstep(149,165,f)
	if opening > 0:
		var fuse := barrel * Transform2D(0.17+sin(phase+0.45)*0.07+kick*0.28,Vector2.ONE*opening,0,Vector2(9,-63))
		var burning := f >= 42 and f < 56
		var index := int(f) - 42 if burning else 0
		var tip := Vector2(FUSE[index]) - Vector2(45,60.5)
		if index == 0:
			part(fuse,"fuse",-20,-29)
		else:
			# 沿引线的两道弯裁切原图，燃烧时保持待机配色。
			var tex := PARTS.get_frame_texture(&"fuse", 0)
			var origin := Vector2(-20,-29) - tex.get_size() / 2
			var region := Rect2(Vector2.ZERO, tex.get_size())
			if index >= 4 and index <= 9:
				region.position.x = tip.x - origin.x
			else:
				region.position.y = tip.y - origin.y
			region.size -= region.position
			draw_set_transform_matrix(fuse)
			draw_texture_rect_region(tex, Rect2(origin + region.position, region.size), region)
		part(fuse,"spark",tip.x,tip.y,int(motion_frame*0.8))
		if not burning:
			part(fuse,"shine",tip.x,tip.y,0,0.8+0.12*sin(motion_frame),fmod(motion_frame*0.07, TAU))
	draw_set_transform_matrix(barrel)
	draw_texture_rect_region(PARTS.get_frame_texture(&"body", 0), BODY_RECT, BODY_REGION)
	var eye := idle_eye_frame()
	if rest > 0.4 or kick > 0.5 or charge > 0.8:
		eye = 2 if rest > 0.78 else 1
	part(barrel,"eye",47,-44,eye,1,0.32+rest*0.22)
	part(barrel,"brow",46,-59+3*charge+2*rest,0,1,0.36+charge*0.43+rest*0.49)
	part(base,"wheel",10,-15,wheel,WHEEL_SCALE)
	var u := (f-56)/24
	if u >= 0 and u < 0.24:
		var fade := Color(1,1,1,1-u/0.24)
		part(barrel,"flash",143,-35,0,1.6+u,0,fade)
		part(barrel,"wave",124+190*u,-35,0,0.55+u*1.5,0,fade)
	if u >= 0 and u < 0.75:
		var v := u/0.75
		var size := 0.39+0.59*v
		var spread := 38*size+64*v
		part(base,"fog",129+65*v,-62-spread,0,size,-0.12*v,Color(1,1,1,0.58*sin(PI*v)))
		part(base,"dust",129+65*v,-62+spread,0,1.1*size,0.12*v,Color(1,1,1,0.5*sin(PI*v)))
