extends Node2D
## 把四邻接的 16 种墙块一次画到透明图集。运行时整块淡出，砖缝和压顶不会各自叠色。
const Ground := preload("res://scripts/plant_walk/garden_ground.gd")
const NORTH := 1
const EAST := 2
const SOUTH := 4
const WEST := 8
const SIZE := Vector2(80,160)
const PITCH := Vector2(88,168)
const RES := 2
const LEAF := preload("res://assets/image/Weather Station/SelectorScreen_Leaf1.png")
const GRASS := preload("res://assets/image/Weather Station/SelectorScreen_Leaf4.png")
const INK := Color("#41231c")
const STONE := Rect2(1006,414,78,82)


static func region(mask: int) -> Rect2:
	var origin := Vector2(mask % 4, floori(mask / 4.0)) * PITCH + Vector2(4,4)
	return Rect2(origin * RES, SIZE * RES)


func _draw() -> void:
	for mask in 16:
		draw_set_transform(region(mask).position, 0, Vector2.ONE * RES)
		if not (mask & SOUTH):
			_front(mask)
		_coping(mask)


func _gradient(rect: Rect2, a: Color, b: Color) -> void:
	var p := rect.position
	var q := rect.end
	draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
			PackedColorArray([a,a,b,b]))


func _bar(x: float, y: float, width: float, height: float, color: Color) -> void:
	draw_rect(Rect2(x,y,width,height),color)


func _front(mask: int) -> void:
	var left := not (mask & WEST)
	var right := not (mask & EAST)
	var x := 3 if left else 0
	var w := 80 - x - (3 if right else 0)
	_bar(x,36,w,123,INK)
	# 用红砖路同一张纹理的两块砖宽度，接缝对齐灰浆，墙面保留较大的砖块。
	draw_texture_rect_region(Ground.SHEET, Rect2(x,43,w,103), Rect2(841,4,168,216),
			Color("#edc0a7"),false,true)
	_gradient(Rect2(x,43,w,23),Color("#3d1219d9"),Color("#6a1c0d00"))
	_gradient(Rect2(x,88,w,58),Color("#47141800"),Color("#3c11168a"))
	for side in [-1,1]:
		if (side == -1 and not left) or (side == 1 and not right):
			continue
		var edge := 3 if side == -1 else 77
		_bar(edge-2,42,4,106,INK)
		for i in 4:
			var length := 19 if i%2==0 else 12
			var start := edge if side == -1 else edge-length
			var y := 45+i*25
			_bar(start-1,y-1,length+2,26,Color("#522824"))
			var src := Rect2(848 + 87*(i%3),8,length*2,44)
			draw_texture_rect_region(Ground.SHEET,Rect2(start,y,length,23),src,
					Color("#fff0cf") if side < 0 else Color("#d6ae9a"),false,true)
			_bar(start+1,y+1,length-2,1,Color("#ffd491aa"))
			_bar(start+1,y+21,length-2,2,Color("#80321f99"))
	# 墙脚石基、背光和两端的草芽。
	_bar(0,143,80,17,INK)
	draw_texture_rect_region(Ground.STREET, Rect2(1 if left else 0,145,80-int(left)-int(right),12),
			Rect2(1006,429,78,25), Color("#ad7c67"),false,true)
	_gradient(Rect2(1,147,78,10),Color("#643b2a00"),Color("#381c21ae"))
	_bar(1,145,78,3,Color("#dfab79"))
	_bar(36,145,2,12,Color("#563028"))
	_bar(38,148,1,8,Color("#ad7960"))
	if left:
		draw_texture_rect(LEAF,Rect2(0,132,26,27),false)
	if right:
		draw_texture_rect(GRASS,Rect2(63,137,17,23),false)


func _coping(mask: int) -> void:
	var north := bool(mask & NORTH)
	var south := bool(mask & SOUTH)
	var west := bool(mask & WEST)
	var east := bool(mask & EAST)
	var h := 80 if south else 36
	if not south:
		_bar(0,h,80,11,INK)
		_bar(int(not west)*2,h,80-2*int(not west)-2*int(not east),8,Color("#a46c49"))
		_bar(2,h,76,2,Color("#f6c48e"))
		_bar(0,h,1,8,Color("#583328"))
	# 无下邻接时露出砖面，有下邻接时压顶向下延伸到下一块。
	draw_texture_rect_region(Ground.STREET, Rect2(0,0,80,h), STONE,Color("#ffe4af"),false,true)
	_gradient(Rect2(0,0,80,h),Color("#fffbd54a"),Color("#bb794539"))
	if not north:
		_bar(0,0,80,2,INK)
		_bar(2,2,76,3,Color("#fffad5"))
	else:
		_bar(0,0,80,1.5,Color("#946743"))
		_bar(2,1.5,76,1,Color("#fff7cf"))
	if not south:
		_bar(0,h-4,80,3,Color("#bc8552"))
		_bar(0,h-1,80,1,Color("#754d39"))
	else:
		_bar(0,40,80,1.5,Color("#a67445"))
		_bar(0,41.5,80,1.5,Color("#fff0bd"))
	for s in [-1,1]:
		var joined := west if s == -1 else east
		var edge := 0 if s == -1 else 80
		if joined:
			_bar(0 if s < 0 else 79,1,1,h-1,Color("#996843"))
			if s < 0:
				_bar(1,3,1,h-7,Color("#fff9d2"))
		var begin := 36 if joined else 0
		if h > begin:
			_bar(edge if s < 0 else edge-2,begin,2,h-begin,INK)
			_bar(2 if s < 0 else 74,begin+1,4,h-begin-1,Color("#fffae0") if s < 0 else Color("#c69059"))
	if not north and (not west or not east):
		if not west:
			draw_colored_polygon(PackedVector2Array([Vector2(1,1),Vector2(8,1),Vector2(1,8)]),INK)
			draw_line(Vector2(3,8),Vector2(9,2),Color("#fffbdf"),2)
		if not east:
			draw_colored_polygon(PackedVector2Array([Vector2(79,1),Vector2(72,1),Vector2(79,8)]),INK)
			draw_line(Vector2(77,8),Vector2(71,2),Color("#d09956"),2)
		var crack := PackedVector2Array([Vector2(26,2),Vector2(29,9),Vector2(26,11),Vector2(31,17)])
		draw_polyline(crack,Color("#98683aac"),1.2,true)
		draw_circle(Vector2(20,11),1.4,Color("#a76f4380"))
		draw_circle(Vector2(23,13),0.9,Color("#a76f4380"))

