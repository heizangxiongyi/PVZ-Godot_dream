@tool
extends Node2D
## HTML 预览的局部坐标，卡面和场内共用同一个姿势。
const PARTS := preload("res://assets/reanim/CoconutCannon/parts.tres")
const FUSE := [Vector2(9,2), Vector2(5,9), Vector2(3.5,15), Vector2(4,20),
	Vector2(7,24), Vector2(13,27), Vector2(20,28), Vector2(29,28.5),
	Vector2(35,30), Vector2(41,34), Vector2(45,40), Vector2(46.5,47),
	Vector2(46,54), Vector2(44,61)]
var f := 0.0

func part(parent: Transform2D, key: StringName, x: float, y: float, frame := 0,
		size := 1.0, angle := 0.0, tint := Color.WHITE):
	var tex := PARTS.get_frame_texture(key, frame % PARTS.get_frame_count(key))
	draw_set_transform_matrix(parent * Transform2D(angle, Vector2.ONE * size, 0, Vector2(x,y)))
	draw_texture(tex, -tex.get_size()/2, tint)

func _draw():
	var breath := sin(PI*f/24)
	var charge := smoothstep(42,55,f)*(1-smoothstep(56,60,f))
	var kick := smoothstep(56,58,f)*(1-smoothstep(58,70,f))
	var rest := smoothstep(63,85,f)*(1-smoothstep(149,170,f))
	var roll := smoothstep(56,60,f)*(1-smoothstep(60,78,f))
	var angle := -0.34 + 0.036*breath*(1-rest) + 0.32*charge - 0.19*kick + 0.5*rest - 0.105*sin(PI*smoothstep(159,179,f))
	var base := Transform2D(0, Vector2(-24*roll,0))
	var barrel := base * Transform2D(angle, Vector2(1-0.09*kick+0.035*charge,1+0.06*kick-0.05*charge),0,
		Vector2(-8*kick-4*charge,-2+breath*2.2*(1-rest)-rest*9))
	var wheel := clampi(int(f)-56,0,23)
	part(base,"wheel",61,-19,wheel,0.91,0,Color(0.69,0.69,0.69))
	var opening := 1.0 if f < 56 else smoothstep(149,165,f)
	if opening > 0:
		var fuse := barrel * Transform2D(0.17+sin(PI*f/24+0.45)*0.07+kick*0.28,Vector2.ONE*opening,0,Vector2(9,-63))
		if f <= 42 or f >= 56:
			part(fuse,"fuse",-20,-29)
		else:
			draw_set_transform_matrix(fuse)
			for i in range(int(f)-42,FUSE.size()-1):
				var a: Vector2 = FUSE[i]-Vector2(45,60.5)
				var b: Vector2 = FUSE[i+1]-Vector2(45,60.5)
				draw_line(a,b,Color("422a1b"),5,true)
				draw_line(a,b,Color("ba8853"),2,true)
		var tip: Vector2 = FUSE[int(f)-42 if f >= 42 and f < 56 else 0]-Vector2(45,60.5)
		part(fuse,"spark",tip.x,tip.y,int(f*0.8),1+0.16*charge)
		part(fuse,"shine",tip.x,tip.y,0,0.8+0.12*sin(f),f*0.07)
	part(barrel,"body",51,-36)
	var eye := int(f)-21 if f >= 21 and f < 36 else 0
	if rest > 0.4 or kick > 0.5 or charge > 0.8:
		eye = 2 if rest > 0.78 else 1
	part(barrel,"eye",47,-44,eye,1,0.32+rest*0.22)
	part(barrel,"brow",46,-59+3*charge+2*rest,0,1,0.36+charge*0.43+rest*0.49)
	part(base,"wheel",10,-15,wheel)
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
