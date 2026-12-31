extends RefCounted
## 相对偏移只在插入时计算，结果是普通关键帧，不留下额外播放状态。
const Film := preload("res://scripts/theater/project.gd")
const NAMES := ["点头","摇头","吃惊后退","开心连跳","生气发抖","垂头丧气","镜头推近","拉回全景"]
# 帧号、左右、上下、角度、宽度、高度、到下一帧的插值方式
const MOVES := [
	[[0],[4,0,10,9,1.03,0.94],[9,0,-2,-2,1,1.02],[13]],
	[[0],[3,-9,0,-8],[7,10,0,8],[11,-7,0,-5],[16]],
	[[0,0,0,0,1,1,"out"],[4,-24,-14,-10,1.1,1.14],[7,-22,0,-7,1.08,0.96],[16]],
	[[0],[3,0,0,0,1.12,0.85,"out"],[8,0,-56,5,0.94,1.08,"in"],[13,0,0,0,1.1,0.86,"out"],
		[17,0,-34,-5,0.97,1.05,"in"],[21,0,0,0,1.06,0.93],[25]],
	[[0],[2,6,0,7],[4,-3,0,1],[6,6,0,7],[8,-3,0,1],[10,6,0,7],[12,-3,0,1],[16]],
	[[0],[12,0,9,12,1.06,0.85],[26,0,9,12,1.06,0.85],[38]]
]


static func act(item:Dictionary,time:float,index:int) -> Array:
	var result := []
	for beat:Array in MOVES[index]:
		var at := Film.frame(time+beat[0]/Film.FPS)
		var p := Film.sample(item,at)
		var face := -1 if p.flip else 1
		p.t = at
		if beat.size()>1:
			p.x += beat[1]*face
			p.y += beat[2]
			p.r += beat[3]*face
		if beat.size()>4:
			p.sx = clampf(p.sx*beat[4],0.02,30)
			p.sy = clampf(p.sy*beat[5],0.02,30)
		if beat!=MOVES[index].back():
			p.curve = beat[6] if beat.size()>6 else "smooth"
		result.append(p)
	return result


static func shot(camera:Dictionary,time:float,subject:Dictionary,box:Rect2) -> Array:
	var initial := Film.sample(camera,time)
	initial.t = Film.frame(time)
	initial.curve = "out" if subject else "smooth"
	if subject.is_empty():
		return [initial,Film.key(time+1,Film.HERE)]
	var end := Film.frame(time+10/Film.FPS)
	var pose := Film.sample(subject,end)
	var trans := Transform2D(deg_to_rad(pose.r),Vector2(-pose.sx if pose.flip else pose.sx,pose.sy),0,Vector2(pose.x,pose.y))
	var area := trans*box
	var zoom := clampf(minf(960/maxf(area.size.x,1),475/maxf(area.size.y,1)),0.1,6.0)
	return [initial,Film.key(end,area.get_center(),zoom)]
