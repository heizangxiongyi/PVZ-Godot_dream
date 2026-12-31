extends Node2D
## 共享一片水面的纹理坐标。岸线只在地图改变时重画，浮桥与通行状态由试玩层管理。
const Ground := preload("res://scripts/plant_walk/garden_ground.gd")
const Flow := preload("res://shaders/workshop_river.gdshader")
const TILE := Ground.TILE
var field: Ground
var shore := Node2D.new()
var water: Array[Vector2i] = []


func _ready() -> void:
	field = get_parent()
	var ripples := ShaderMaterial.new()
	ripples.shader = Flow
	material = ripples
	add_child(shore)
	shore.draw.connect(_draw_banks)
	field.draw.connect(queue_redraw)


func _draw() -> void:
	water.clear()
	for y in field.rows.size():
		var line := field.rows[y]
		var x := line.find("D")
		while x >= 0:
			var end := x+1
			while end < line.length() and line[end]=="D":
				end += 1
			for col in range(x,end):
				water.append(Vector2i(col,y))
			draw_texture_rect(Ground.NIGHT_WATER,Rect2(x*TILE,y*TILE,(end-x)*TILE,TILE),false)
			x = line.find("D",end)
	shore.queue_redraw()


func _draw_banks() -> void:
	for cell in water:
		var center := (Vector2(cell)+Vector2.ONE*0.5)*TILE
		for side: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var neighbor := field.at(cell+side)
			if neighbor != "D" and neighbor != "":
				_bank(center,side,neighbor,cell.x*37 + cell.y*11 + side.x*5 + side.y*3)
		# 短弧和泡沫点标出水流，留出中央区域让桥面清晰可见。
		var seed_value := (cell.x*541+cell.y*701+cell.y*cell.x*187) % 887
		if seed_value % 4 != 0:
			var at := center + Vector2(seed_value%23-11,seed_value%43-20)
			var radius := 12 + seed_value%9
			var angle := 0.08 * sin(seed_value)
			shore.draw_arc(at,radius,(0.22+angle)*PI,(0.76+angle)*PI,9,Color("#84edf968"),1.5,true)
			if seed_value % 3 == 0:
				shore.draw_arc(at,radius+5,0.27*PI,0.61*PI,8,Color("#a2ffff80"),1.3,true)
				shore.draw_circle(at+Vector2(-radius,9),1.9,Color("#e3ffffba"),true,-1,true)
	# 两段直岸拐弯时用同心短弧衔接水线，避免断口。
	for cell in water:
		for diagonal: Vector2i in [Vector2i(-1,-1),Vector2i(1,-1),Vector2i(1,1),Vector2i(-1,1)]:
			if field.at(cell+Vector2i(diagonal.x,0)) != "D" or field.at(cell+Vector2i(0,diagonal.y)) != "D":
				continue
			if field.at(cell+diagonal) in ["","D"]:
				continue
			var corner := Vector2(cell*TILE)+Vector2(diagonal+Vector2i.ONE)*TILE*0.5
			var facing := Vector2(-diagonal).angle()
			for stripe in [[9.0,18.0,"#081f48a6"],[6.0,12.0,"#01bedb87"],[5.0,7.5,"#7cfef4af"],[5.0,3.2,"#dcffffbc"],[2.5,5.0,"#765135"],[5.0,2.0,"#302834"]]:
				shore.draw_arc(corner,stripe[0],facing-PI/4,facing+PI/4,8,Color(stripe[2]),stripe[1],true)


func _bank(center: Vector2, side: Vector2i, neighbor: String, variation: int) -> void:
	var inward := -Vector2(side)
	var along := Vector2(side.y,-side.x)
	var start := center - (inward+along)*TILE*0.5
	var end := start+along*TILE
	var path := PackedVector2Array()
	for i in 11:
		var wobble := sin(i*1.8+variation)*1.35 + sin(i*0.66-variation)*1.6
		path.append(start+along*i*8+inward*(5.0 if i in [0,10] else 5.0+wobble))
	shore.draw_line(start+inward*9,end+inward*9,Color("#081f48a6"),18)
	shore.draw_line(start+inward*6,end+inward*6,Color("#01bedb87"),12)
	shore.draw_polyline(path,Color("#7cfef4af"),7.5,true)
	shore.draw_polyline(path,Color("#dcffffbc"),3.2,true)
	if neighbor == "w":
		return
	var bank := path.duplicate()
	bank.append(end-inward*0.6)
	bank.append(start-inward*0.6)
	shore.draw_colored_polygon(bank,Color("#765135"))
	shore.draw_polyline(path,Color("#302834"),2.0,true)
	shore.draw_line(start+inward,end+inward,Color("#e8ba7f"),2.4,true)
	if posmod(variation,3) == 0:
		_pebble(start+along*17+inward*3,7)
		_pebble(start+along*27+inward*5,4)
	if neighbor in ["g","f","N"] and posmod(variation,4) <= 1:
		var root := start+along*(48 + posmod(variation,18))
		for i: int in [-1,0,1]:
			var tip: Vector2 = root+inward*(13-absi(i)*4)+along*i*9
			shore.draw_line(root,tip,Color("#12372e"),6,true)
			shore.draw_line(root,tip,Color("#88c739" if i==0 else "#50a233"),3.4,true)


func _pebble(at: Vector2, radius: float) -> void:
	shore.draw_circle(at,radius+1.0,Color("#263342"),true,-1,true)
	shore.draw_circle(at,radius,Color("#87939d"),true,-1,true)
	shore.draw_circle(at-Vector2.ONE*radius*0.28,radius*0.52,Color("#ced0be"),true,-1,true)
