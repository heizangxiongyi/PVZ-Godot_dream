extends Node2D
## 独立绘制的漫画表情。只读时间轴，暂停、回拖和导出时保持同一姿势。
const ITEMS := {
	"heart":"怦然心动","question":"满头问号","alert":"突然惊叹",
	"anger":"气鼓鼓","sweat":"汗滴","stars":"闪闪星光"
}
const INK := Color("#301e36")
const WHITE := Color("#fffdf5")
var _id := ""
var _t := 0.0


func setup(id:String) -> void:
	_id = id
	_t = 0
	queue_redraw()


func pose(_action:String,time:float) -> void:
	if time!=_t:
		_t = time
		queue_redraw()


func bounds() -> Rect2:
	return Rect2(-60,-60,120,120)


# 三次贝塞尔曲线。每三点为两个控制点和一个终点。
func _curve(p:Array) -> PackedVector2Array:
	var result := PackedVector2Array([p[0]])
	for i in range(0,p.size()-1,3):
		var start:Vector2 = p[i]
		for step in range(1,13):
			result.append(start.bezier_interpolate(p[i+1],p[i+2],p[i+3],step/12.0))
	return result


func _fill(p:PackedVector2Array,color:Color,stroke:=4.0) -> void:
	draw_colored_polygon(p,color)
	var ring := p.duplicate()
	if ring[0]!=ring[-1]:ring.append(ring[0])
	draw_polyline(ring,INK,stroke,true)


func _line(p:PackedVector2Array,color:Color,w:float) -> void:
	draw_polyline(p,color,w,true)
	draw_circle(p[0],w/2,color,true,-1,true)
	draw_circle(p[-1],w/2,color,true,-1,true)


func _star(at:Vector2,r:float,angle:float,color:Color) -> void:
	draw_set_transform(at,angle,Vector2.ONE*r)
	_fill([Vector2(0,-1),Vector2(.25,-.26),Vector2(.83,0),Vector2(.25,.26),
			Vector2(0,1),Vector2(-.25,.26),Vector2(-.83,0),Vector2(-.25,-.26)],color,3.0/r)
	draw_circle(Vector2(0,-.05),.16,WHITE,true,-1,true)


func _heart(at:Vector2,s:float,tilt:float,color:Color) -> void:
	draw_set_transform(at,tilt,Vector2.ONE*s)
	_fill(_curve([Vector2(0,-20),Vector2(15,-45),Vector2(50,-29),Vector2(35,-1),
		Vector2(27,14),Vector2(11,26),Vector2(0,34),
		Vector2(-11,26),Vector2(-27,14),Vector2(-35,-1),
		Vector2(-50,-29),Vector2(-15,-45),Vector2(0,-20)]),color,4.5)
	draw_colored_polygon(_curve([Vector2(28,5),Vector2(13,18),Vector2(-4,23),Vector2(-21,13),
		Vector2(-15,19),Vector2(-5,28),Vector2(0,31),Vector2(11,23),Vector2(22,14),Vector2(28,5)]),Color("#d92059"))
	_line(_curve([Vector2(-29,-11),Vector2(-28,-20),Vector2(-23,-23),Vector2(-18,-23)]),WHITE,5)
	draw_circle(Vector2(-27,-3),2.5,WHITE)


func _drop(at:Vector2,s:float,tilt:float) -> void:
	draw_set_transform(at,tilt,Vector2.ONE*s)
	_fill(_curve([Vector2(0,-39),Vector2(-7,-23),Vector2(-26,-4),Vector2(-26,11),
		Vector2(-26,46),Vector2(26,46),Vector2(26,11),
		Vector2(26,-4),Vector2(7,-23),Vector2(0,-39)]),Color("#54defb"),4.5)
	draw_colored_polygon(_curve([Vector2(-21,22),Vector2(-3,31),Vector2(19,14),Vector2(17,-6),
		Vector2(35,23),Vector2(-1,48),Vector2(-21,22)]),Color("#268dec"))
	_line(_curve([Vector2(-16,10),Vector2(-16,5),Vector2(-14,1),Vector2(-9,-5)]),WHITE,6)
	draw_circle(Vector2(-13,19),3,WHITE,true,-1,true)


func _question() -> void:
	var b := sin(_t*5)
	draw_set_transform(Vector2(-5,3+b*4),b*.12,Vector2.ONE)
	var hook := _curve([Vector2(-22,-15),Vector2(-21,-41),Vector2(23,-41),Vector2(22,-16),
		Vector2(22,-1),Vector2(0,-3),Vector2(0,10)])
	for color in [INK,Color("#88f2ff")]:
		var w := 24.0 if color==INK else 15.0
		_line(hook,color,w)
		draw_circle(Vector2(0,34),w/2,color,true,-1,true)
	_line(_curve([Vector2(-19,-25),Vector2(-16,-32),Vector2(-10,-35),Vector2(-3,-35)]),WHITE,3)
	draw_circle(Vector2(-2,32),2.7,WHITE)
	_star(Vector2(39,-32),12+b*2,.25,Color("#fff07c"))


func _alert() -> void:
	var pop:float = pow(maxf(0,sin(_t*7)),4)
	draw_set_transform(Vector2(0,2-pop*5),.13,Vector2(1.0-pop*.06,1.0+pop*.06))
	_fill(_curve([Vector2(-8,13),Vector2(-9,6),Vector2(-18,-19),Vector2(-18,-31),
		Vector2(-18,-49),Vector2(18,-49),Vector2(18,-31),
		Vector2(18,-19),Vector2(9,6),Vector2(8,13)]),Color("#ffcb33"),5)
	_line([Vector2(-9,-32),Vector2(-7,-21)],WHITE,5)
	draw_circle(Vector2(0,33),14,INK,true,-1,true)
	draw_circle(Vector2(0,33),9.5,Color("#ffae24"),true,-1,true)
	draw_circle(Vector2(-2,30),3,WHITE)
	for d in [-1,1]:
		var x:float = d*(27+pop*4)
		_fill([Vector2(x,-12),Vector2(x+d*15,-27),Vector2(x+d*20,-15)],Color("#fff372"),3)


func _anger() -> void:
	var wave := sin(_t*12)
	for i in 4:
		draw_set_transform(Vector2(wave*2,0),i*PI/2+.17+wave*.045,Vector2.ONE*(.99+wave*.05))
		_fill(_curve([Vector2(7,-43),Vector2(14,-25),Vector2(25,-14),Vector2(43,-7),
			Vector2(27,-7),Vector2(17,-8),Vector2(7,-7),
			Vector2(8,-17),Vector2(7,-27),Vector2(7,-43)]),Color("#ff4b42"),4)
		_line([Vector2(12,-19),Vector2(12,-13),Vector2(18,-13)],Color("#ffb282"),3)


func _draw() -> void:
	var b := sin(_t*4)
	match _id:
		"heart":
			_heart(Vector2(-9,9-b*4),.99+.08*cos(_t*8),-.21,Color("#ff457e"))
			_heart(Vector2(28,-29+b*4),.54+.05*b,.28,Color("#ff89a8"))
			_star(Vector2(-36,-32),10+2*b,-.1,Color("#ffed77"))
		"question":_question()
		"alert":_alert()
		"anger":_anger()
		"sweat":
			_drop(Vector2(-11,1+b*9),1.03,-.27)
			_drop(Vector2(32,-18-b*6),.54,-.6)
		"stars":
			_star(Vector2(-13,0),36+5*b,.12+.09*b,Color("#ffcd34"))
			_star(Vector2(28,-29),19-4*b,.12+_t*.6,Color("#fff17e"))
			_star(Vector2(31,25),15-4*b,-.2,Color("#76fff2"))
			_star(Vector2(-40,35),9+2*b,.32,Color("#ffa847"))
