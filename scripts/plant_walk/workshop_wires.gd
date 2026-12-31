extends Node2D
## 每段电缆的一半由当前格绘制，格边处两侧共用位置与距离值。
## 电网状态变化才重建网格。焦点只改一个材质参数，电流由着色器移动。
const CURRENT := preload("res://shaders/workshop_current.gdshader")
const TILE := 80.0
const WIDTH := 12.0
const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
var _mesh := MeshInstance2D.new()
var _shader := ShaderMaterial.new()
var _state := {} # (列,行,通道) -> (本地网络编号,距输入格数,是否通电,是否端点)
var _focus_pos := Vector3i(-1,-1,0)
var _focus_id := -1
var _vertices := PackedVector2Array()
var _uv := PackedVector2Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func _init() -> void:
	_shader.shader = CURRENT
	_mesh.material = _shader
	add_child(_mesh)


func sync(wires: Dictionary, objects: Dictionary, rules, editing: bool) -> void:
	var nets := {}
	var next := {}
	for cell: Vector2i in wires:
		for ch in [1,2]:
			if not (int(wires[cell]) & ch):
				continue
			var net: int = rules.network_at(cell,ch)
			if net >= 0 and not nets.has(net):
				nets[net] = nets.size()+1
			var key: String = objects.get(cell,"")
			var terminal := key in ["plate"+str(ch),"lever"+str(ch),"gate"+str(ch)]
			var live: bool = not editing and rules.live_at(cell,ch)
			var distance: int = rules.distance_at(cell,ch) if live else -1
			next[Vector3i(cell.x,cell.y,ch)] = Vector4i(nets.get(net,0),distance,int(live),int(terminal))
	if not editing:
		_focus_pos = Vector3i(-1,-1,0)
	if next != _state:
		_state = next
		_rebuild(wires)
	_refresh_focus()


func focus_at(cell: Vector2i, channel: int) -> void:
	var key := Vector3i(cell.x,cell.y,channel)
	if _focus_pos != key:
		_focus_pos = key
		_refresh_focus()


func _refresh_focus() -> void:
	var item: Vector4i = _state.get(_focus_pos,Vector4i.ZERO)
	if item.x != _focus_id:
		_focus_id = item.x
		_shader.set_shader_parameter("focus_id",_focus_id)


func _rebuild(wires: Dictionary) -> void:
	if _state.is_empty():
		_mesh.mesh = null
		return
	# 金色在下，青色在上。同一批网格中后画的线带有自己的绝缘外皮。
	for ch in [1,2]:
		for cell: Vector2i in wires:
			if int(wires[cell]) & ch:
				_cell(wires,cell,ch)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_mesh.mesh = result
	_vertices.clear()
	_uv.clear()
	_colors.clear()
	_indices.clear()


func _cell(wires: Dictionary, cell: Vector2i, ch: int) -> void:
	var info: Vector4i = _state[Vector3i(cell.x,cell.y,ch)]
	var center := (Vector2(cell)+Vector2.ONE*0.5)*TILE
	var dual := int(wires[cell]) == 3
	var lane := -9.0 if ch == 1 else 9.0
	var links: Array[Vector2i] = []
	var crossing := dual
	for dir: Vector2i in DIRS:
		var mask: int = wires.get(cell+dir,0)
		if mask & ch:
			links.append(dir)
		if mask == 3:
			crossing = false
	crossing = crossing and links.size() == 2 and links[0] == -links[1]
	# 共线路段错开两股，正交交叉在中心留一段拱形的包胶跨线。
	var joint := center
	if dual and not crossing:
		joint += Vector2(lane,lane)
	var ends: Array[Vector2] = []
	var phases: Array[float] = []
	for dir in links:
		var other := cell+dir
		var border := center + Vector2(dir)*40
		if dual and int(wires[other]) == 3:
			border += Vector2(absi(dir.y),absi(dir.x))*lane
		ends.append(border)
		var neighbor: Vector4i = _state[Vector3i(other.x,other.y,ch)]
		phases.append(0.5*float(info.y+neighbor.y))
	# UV 的纵坐标按每张网 16 个单位分段。0 是普通线，4 是接头，8 是跨线护套。
	var band := float(info.x)*16.0
	var paint := Color(1.0 if ch == 2 else 0.0,float(info.z),0.0,1.0)
	if links.size() == 2:
		var path := PackedVector2Array([ends[0]])
		if crossing and ch == 2:
			var axis := Vector2(links[1])
			for i in range(-4,5):
				var t := i * 0.25
				path.append(center+axis*27.0*t+axis.orthogonal()*9.0*pow(1.0-t*t,2))
		elif links[0] != -links[1]:
			var p := joint+Vector2(links[0])*21.0
			var q := joint+Vector2(links[1])*21.0
			for i in 7:
				var t := float(i)/6.0
				path.append(p.lerp(joint,t).lerp(joint.lerp(q,t),t))
		else:
			path.append(joint)
		path.append(ends[1])
		_strip(path,phases[0],phases[1],float(info.y),band,paint)
		if crossing and ch == 2:
			for dir in links:
				var axis := Vector2(dir)
				var pos := center+axis*17.0+Vector2(links[1]).orthogonal()*3.2
				_strip(PackedVector2Array([pos-axis*2.5,pos+axis*2.5]),0,0,0,band+8.0,paint)
	else:
		for i in links.size():
			var path := PackedVector2Array([joint,ends[i]])
			_strip(path,float(info.y),phases[i],float(info.y),band,paint)
	if links.size() != 2 or info.w == 1:
		_socket(joint,band+4.0,paint)
	# 机关覆盖格心，两侧补小接线柱，独立放线且未连到相邻格时也能辨认接入。
	if info.w == 1:
		for side in [-1,1]:
			_socket(center+Vector2(34*side,-14),band+4.0,paint,6.0)


func _socket(pos: Vector2, band: float, paint: Color, radius := 11.0) -> void:
	var first := _vertices.size()
	for sign_y in [-1,1]:
		for sign_x in [-1,1]:
			var offset := Vector2(sign_x,sign_y)
			_vertices.append(pos+offset*radius)
			_uv.append(offset+Vector2(0,band))
			_colors.append(paint)
	_quad(first)


func _quad(i: int) -> void:
	_indices.append_array(PackedInt32Array([i,i+1,i+2,i+1,i+3,i+2]))


func _strip(points: PackedVector2Array, start: float, end: float, middle: float, band: float, paint: Color) -> void:
	var distance := 0.0
	var total := 0.0
	for i in range(1,points.size()):
		total += points[i].distance_to(points[i-1])
	for i in points.size():
		var here := points[i]
		var before := points[maxi(0,i-1)]
		var after := points[mini(points.size()-1,i+1)]
		var tangent := (here-before).normalized() + (after-here).normalized()
		var offset := tangent.normalized().orthogonal()*WIDTH
		distance += here.distance_to(before)
		var t := distance / maxf(total,0.001)
		var phase := lerpf(start,end,t)
		if points.size() > 2:
			phase = lerpf(middle,start if t<0.5 else end,absf(t*2.0-1.0))
		for side in [-1,1]:
			_vertices.append(here+offset*side)
			_uv.append(Vector2(phase,band+side))
			_colors.append(paint)
		if i>0:
			_quad(_vertices.size()-4)

