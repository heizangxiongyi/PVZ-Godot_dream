extends Node2D
## 灌木由外部燃烧时钟驱动。化灰后只在短暂的散灰阶段启用自身的时钟。
const FLAMES := [
	preload("res://assets/reanim/FirePea/fire4b.png"),
	preload("res://assets/reanim/FirePea/fire5.png"),
	preload("res://assets/reanim/FirePea/fire5b.png"),
	preload("res://assets/reanim/FirePea/fire6.png"),
	preload("res://assets/reanim/FirePea/fire6b.png"),
]
const FIRE_BED := [
	preload("res://assets/reanim/FirePea/Torchwood_fire1a.png"),
	preload("res://assets/reanim/FirePea/Torchwood_fire1b.png"),
	preload("res://assets/reanim/FirePea/Torchwood_fire1c.png"),
]
const TILE := Rect2(0,0,80,80)
const TAIL := 0.84
const FPS := 30.0
const SHADE := '<ellipse cx="42" cy="66" rx="34" ry="10" fill="#160b23" opacity=".30"/><ellipse cx="39" cy="65" rx="24" ry="6" fill="#190f1d" opacity=".39"/>'
static var _cache := {}
var _key := ""
var _body: Texture2D
var _age := -1.0
var _progress := 0.0
var _cleared := false
var _tail := 0.0
var _seed := 0


static func _path(d: String, fill: String, stroke := "none", width := 1.0) -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [d,fill,stroke,width]


static func _gradient(id: String, start: String, end: String) -> String:
	return '<linearGradient id="%s" x1="0" y1="0" x2="0" y2="1"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [id,start,end]


static func _leaf(x: int, y: int, angle: int, size: float, dry := false) -> String:
	var s := '<g transform="translate(%d %d) rotate(%d) scale(%s)">' % [x,y,angle,size]
	if dry:
		s += _path("M0 1 Q-8 -4 -5 -11 L-3 -9 L-3 -14 L3 -18 L4 -12 L6 -13 Q8 -7 0 1Z","url(#straw)","#4b241c",1.8)
		s += _path("M0 -1 L-1 -7 L2 -15 M-1 -7 L3 -10","none","#a34b1e",1.2)
		s += _path("M-3 -10 L-1 -13 L2 -16","none","#fff4ad",1.6)
	else:
		s += _path("M0 1 C-9 -3 -6 -15 3 -19 C1 -15 11 -6 0 1Z","url(#bud)","#10351c",1.6)
		s += _path("M0 0 Q-1 -9 3 -17 Q6 -5 0 0Z","#327d14")
		s += _path("M-3 -8 Q-3 -12 1 -15","none","#d2f764",1.6)
	return s + '</g>'


static func _berries(x: int, y: int) -> String:
	var s := '<g transform="translate(%d %d)">' % [x,y]
	for pos: Vector2i in [Vector2i(-3,-1), Vector2i(4,-3), Vector2i(2,4)]:
		s += '<circle cx="%d" cy="%d" r="4.2" fill="url(#fruit)" stroke="#502320" stroke-width="1.5"/>' % [pos.x,pos.y]
		s += '<circle cx="%d" cy="%d" r="1.35" fill="#fff4c8"/>' % [pos.x-1,pos.y-2]
	return s + '</g>'


static func _green() -> String:
	# 深色灌木团承托前后两层叶簇，浅色嫩梢与浆果在草坪上也能辨认。
	var s := _path("M10 56 Q0 52 7 42 Q0 30 14 27 Q9 17 25 17 Q27 5 40 11 Q51 1 58 16 Q72 12 69 30 Q82 34 73 46 Q80 58 65 60 Q62 71 48 66 Q41 73 31 66 Q15 73 14 61Z","url(#back)","#122b1d",3.1)
	s += _path("M6 41 Q8 25 21 31 Q19 18 34 21 Q42 9 52 21 Q66 16 64 32 Q72 31 74 40 Q69 36 63 43 Q51 37 42 48 Q31 38 20 45 Q16 37 6 41Z","url(#face)","#184e15",1.9)
	s += _path("M8 37 Q11 28 20 32 M24 27 Q26 20 34 22 M55 22 Q62 20 62 29","none","#c5f451",2.5)
	for leaf in [
		[31,24,-42,0.93], [35,25,-7,1.14], [38,26,27,1.14], [40,26,61,0.86],
		[18,37,-64,0.94], [19,35,-16,0.91], [19,36,25,0.79],
		[58,32,-25,0.82], [58,33,30,1.04], [59,34,66,0.9],
	]:
		s += _leaf(leaf[0],leaf[1],leaf[2],leaf[3])
	s += _path("M10 51 Q9 40 23 40 Q22 33 33 35 Q37 23 47 32 Q58 29 59 42 Q68 39 70 48 Q69 58 56 57 Q50 66 36 57 Q24 64 21 55 Q13 58 10 51Z","url(#face)","#0b421c",2.1)
	s += _path("M13 47 Q14 42 21 43 M27 39 L31 38 M37 34 Q40 28 46 34 M59 46 Q63 42 67 46","none","#a9e83a",2.0)
	for leaf in [
		[19,47,-97,0.85], [20,49,-133,0.94], [21,50,-162,0.85],
		[43,42,-51,0.96], [43,42,-6,0.96], [44,43,44,1.0],
		[62,49,65,0.83], [62,49,112,0.85], [61,50,142,0.96],
		[37,52,-94,0.9], [38,53,-146,0.88], [38,54,179,0.89], [39,53,125,0.88],
	]:
		s += _leaf(leaf[0],leaf[1],leaf[2],leaf[3])
	s += _berries(25,40) + _berries(55,47)
	return s


static func _branch(d: String, width: float) -> String:
	var s := _path(d,"none","#351f22",width+3.2)
	s += _path(d,"none","#9b5329",width)
	return s + '<g transform="translate(-0.8 -0.8)">' + _path(d,"none","#efac53",width*0.36) + '</g>'


static func _dry() -> String:
	var s := _path("M10 60 Q16 53 24 56 L26 48 L47 44 L56 51 L64 50 L61 56 L73 60 L57 66 L39 68 L17 66Z","#75401e","#391f1b",2.4)
	s += _branch("M36 64 L23 51 L17 33 L9 27 M26 51 L29 38 L25 31 M16 35 L18 22 M28 55 L12 51 L6 43",3.5)
	s += _branch("M42 63 L58 48 L68 45 L74 36 M56 49 L59 33 L67 23 M59 33 L53 24 L56 14 M51 56 L65 57 L73 51",3.8)
	s += _branch("M39 64 L43 50 L36 38 L40 21 L34 11",7.0)
	s += _branch("M39 37 L28 24 L28 15 M37 38 L50 31 L51 23 M41 22 L47 12 M43 51 L51 44",3.5)
	s += _path("M37 57 L30 46 L19 43 M43 60 L55 52 L59 40","none","#372121",3.0)
	s += _path("M8 61 L3 54 Q13 53 18 59 L17 53 L32 64 L37 60 L45 66 L56 56 L56 62 L70 56 L65 64 Q54 69 40 68 Q21 70 8 61Z","url(#straw)","#44251e",2.4)
	for leaf in [
		[17,32,-60,0.84], [17,32,-3,0.98], [29,24,-46,0.86],
		[38,20,-31,0.95], [42,20,23,1.03], [59,32,25,1.06], [59,32,59,0.95],
		[26,49,-24,0.81], [26,50,-68,0.85], [50,45,32,0.84], [62,54,42,0.98],
		[31,66,-61,1.04], [45,66,18,0.8], [45,66,75,1.02],
	]:
		s += _leaf(leaf[0],leaf[1],leaf[2],leaf[3],true)
	return s


static func _heap() -> String:
	var s := _path("M6 68 L12 64 L17 64 L19 61 L24 62 L32 54 L37 55 L43 51 L50 55 L52 59 L58 58 L63 64 L71 66 Q60 72 42 72 Q20 73 6 68Z","#25212a","#120f18",2.2)
	s += _path("M15 65 L25 62 L31 55 L38 57 L43 52 L50 56 L50 60 L56 60 L64 65 L51 64 L47 62 L38 65 L34 62 L30 65 L24 64Z","url(#ash)")
	s += _path("M27 61 L33 56 L37 58 M41 56 L43 54 L47 55 M53 61 H56 M17 66 H19","none","#a69c99",1.8)
	s += _path("M36 60 L42 57 L39 62 Z M46 59 L50 62 H44 Z M12 72 L20 71 L18 73 Z M65 71 L73 69 L71 72Z","#14131d")
	return s


static func _bake(body: String) -> Texture2D:
	var defs := _gradient("back","#52ba25","#064129") + _gradient("face","#9fe43b","#1b7c27")
	defs += _gradient("bud","#b9ed41","#328411") + _gradient("fruit","#ff7450","#af152d")
	defs += _gradient("straw","#ffdc6c","#ac4720") + _gradient("ash","#817778","#494045")
	defs += '<radialGradient id="heat"><stop stop-color="#ffac21"/><stop offset=".48" stop-color="#ff5406" stop-opacity=".55"/><stop offset="1" stop-color="#ff3700" stop-opacity="0"/></radialGradient>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><defs>' + defs + '</defs><g stroke-linecap="round" stroke-linejoin="round">' + body + '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg,3.0) != OK:
		push_error("工坊灌木贴图生成失败")
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func icon(key: String) -> Texture2D:
	if not _cache.has(key):
		var body := _dry() if key == "dry_bush" else _green()
		_cache[key] = _bake(SHADE+body)
		_cache[key+"_body"] = _bake(body)
	return _cache[key]


func _ready() -> void:
	set_process(_cleared and visible)


func setup(key: String) -> void:
	_key = key
	icon(key)
	_body = _cache[key+"_body"]
	if not _cache.has("ash"):
		_cache["ash"] = _bake(_heap())
		_cache["shadow"] = _bake(SHADE)
		_cache["heat"] = _bake('<circle cx="40" cy="40" r="40" fill="url(#heat)"/>')
		_cache["smoke"] = _bake(_path("M23 65 C7 65 4 44 14 38 Q9 23 25 22 C35 2 61 10 60 31 C80 36 74 60 61 60 Q40 74 23 65Z","url(#ash)"))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_reset()


func _reset() -> void:
	_age = -1.0
	_progress = 0.0
	_cleared = false
	_tail = 0.0
	set_process(false)
	show()
	queue_redraw()


func sync(elapsed: float, duration: float, cleared: bool) -> void:
	# cleared 可能在离开、继续移动或其他机关更新时被重复同步。
	if cleared:
		if not _cleared:
			_cleared = true
			_progress = 1.0
			_tail = 0.0
			set_process(true)
			queue_redraw()
		return
	if elapsed < 0.0:
		if _cleared or _age >= 0.0:
			_reset()
		return
	if _cleared:
		_reset()
	if _age < 0.0:
		# 格子决定火苗起始帧、灰屑方向，整片着火时避免同一相位。
		_seed = int(absf(position.x*11 + position.y*7)/80.0)
	elif int(elapsed*FPS) == int(_age*FPS) and elapsed < duration:
		return
	_age = elapsed
	_progress = clampf(elapsed / maxf(duration,0.001),0.0,1.0)
	queue_redraw()


func _process(delta: float) -> void:
	var frame := int(_tail*FPS)
	_tail += delta
	if _tail >= TAIL:
		hide()
		set_process(false)
	elif int(_tail*FPS) != frame:
		queue_redraw()


func _draw() -> void:
	if _body == null:
		return
	draw_set_transform(Vector2(-40,-40))
	if _age < 0.0 and not _cleared:
		draw_texture_rect(_cache[_key],TILE,false)
		return
	var p := _progress
	var tail := _tail / TAIL
	var fading := 1.0 - smoothstep(0.44,0.98,tail)
	var fall := clampf((p-0.68)/0.32,0.0,1.0)
	draw_texture_rect(_cache["shadow"],TILE,false,Color(1,1,1,fading*(1.0-fall*0.4)))
	if p > 0.32:
		_smoke(p,tail)
	if p < 0.68:
		var fire := (0.15 + 0.85*smoothstep(0.0,0.18,p)) * (1.0-smoothstep(0.38,0.65,p))
		if fire > 0.0:
			draw_texture_rect(_cache["heat"],Rect2(-16,-21,112,113),false,Color(1,1,1,fire*0.83))
			_flame(40.0,42.0,80.0,fire,2)
		var tint := Color.WHITE.lerp(Color(1,0.52,0.14),smoothstep(0.03,0.28,p))
		tint = tint.lerp(Color(0.086,0.066,0.065),smoothstep(0.20,0.48,p))
		draw_texture_rect(_body,TILE,false,tint)
		if p > 0.33:
			_coals(p)
		if fire > 0.0:
			_front_flames(fire)
	elif p < 1.0:
		_crumble(fall)
	if p < 0.85:
		_sparks(p)
	if fall > 0.0:
		_ash(fall,tail,fading)


func _flame(x: float, foot: float, height: float, amount: float, phase: int) -> void:
	var frame := (int(_age*12.0)+phase+_seed)%FLAMES.size()
	var angle := _age*14.0 + phase*2.7 + _seed
	var h := height * amount * (1.0 + 0.07*sin(angle))
	var w := height * (0.46+amount*0.47)
	draw_texture_rect(FLAMES[frame],Rect2(x+sin(angle)*2.5-w*0.5,foot-h,w,h),false,Color(1,1,1,minf(1.0,amount*2.8)))


func _front_flames(fire: float) -> void:
	var t := _progress
	var left := smoothstep(0.06,0.23,t)*(1.0-smoothstep(0.37,0.57,t))
	var right := smoothstep(0.11,0.29,t)*(1.0-smoothstep(0.41,0.64,t))
	draw_texture_rect(_cache["heat"],Rect2(-5,-4,90,90),false,Color(1,1,1,fire*0.65))
	if left > 0.0:
		_flame(18.0,55.0,51.0,left,1)
	if right > 0.0:
		_flame(62.0,54.0,51.0,right,4)
	var frame := (int(_age*14.0)+_seed)%FIRE_BED.size()
	var size := Vector2(77,40) * (0.42+fire*0.58)
	draw_texture_rect(FIRE_BED[frame],Rect2(Vector2(40,68)-size*Vector2(0.5,1),size),false,Color(1,0.87,0.64,fire))
	_flame(39.0,65.0,66.0,fire,0)


func _coals(p: float) -> void:
	# 焦黑时仍能看到几道细小的橘红裂纹，沿原本的叶片与枝干熄灭。
	var a := smoothstep(0.33,0.46,p)*(1.0-smoothstep(0.57,0.68,p))
	var glow := Color(1.0,0.34,0.06,a)
	var hot := Color(1.0,0.85,0.38,a)
	draw_line(Vector2(39,38),Vector2(43,49),glow,2.4,true)
	draw_line(Vector2(42,49),Vector2(39,58),glow,1.6,true)
	draw_line(Vector2(40,42),Vector2(41,46),hot,1.5,true)
	draw_line(Vector2(29,25),Vector2(35,34),glow,1.6,true)
	draw_line(Vector2(19,46),Vector2(27,50),glow,1.7,true)
	draw_line(Vector2(59,35),Vector2(64,29),glow,1.7,true)
	for i in 15:
		var at := Vector2(15+(i*19)%51,22+(i*11)%39)
		draw_circle(at,1.1+sin(_age*23.0+i)*0.55,hot if i%4==0 else glow)


func _sparks(p: float) -> void:
	for i in 19:
		var age := (p-0.03-float((i*13+_seed)%19)*0.024)/0.35
		if age <= 0.0 or age >= 1.0:
			continue
		var side := float((i*29)%57)-27.0
		var x := 40.0 + side*(0.78+age*0.42) + 5.0*sin(6.0*age+i)
		var y := 59.0 - float(i%4)*7.0 - age*(56.0+float(i%3)*13.0)
		var tip := Vector2(x,y)
		var end := tip+Vector2(sin(i+age),2.0+float(i%4))
		var alpha := sin(age*PI)
		draw_line(tip,end,Color(1.0,0.24,0.03,alpha),3.4,true)
		draw_line(tip,end,Color(1.0,0.95,0.39,alpha),1.6,true)


func _smoke(p: float, tail: float) -> void:
	for i in 5:
		var u := (p-0.32+tail*0.64-i*0.092)/0.69
		if u <= 0.0 or u >= 1.0:
			continue
		var w := 17.0 + u*28.0
		var x := 20.0 + float((i*23)%40) + 8.0*u + sin(i+u*6.0)*4.0
		var y := 25.0 + i*7.0 - 63.0*u
		draw_texture_rect(_cache["smoke"],Rect2(x-w*0.5,y-w*0.5,w,w),false,Color(1.4,1.35,1.4,sin(PI*u)*0.36))


func _crumble(fall: float) -> void:
	# 沿用原焦化动画的顺序。先蚀掉下缘，再让残留的树冠分块落入灰堆。
	var source_scale := _body.get_width() / 80.0
	for i in 16:
		var jitter := float((i*7+_seed)%13)/12.0
		var t := clampf((fall-jitter*0.115)/0.885,0.0,1.0)
		var x := i*5.0
		var drop := t*t*63.0
		var h := minf(72.0-drop,72.0 * (1.0-t*(0.83+jitter*0.27)))
		if h > 3.0:
			var source := Rect2(x*source_scale,0,5.0*source_scale,h*source_scale)
			var dest := Rect2(x+(40.0-x)*t*t*0.25,drop,5.3,h)
			draw_texture_rect_region(_body,dest,source,Color(0.086,0.066,0.065))
		if t > 0.07 and t < 0.95 and i >= 2 and i < 14:
			for bit in 3:
				var u := fposmod(t*2.7+bit*0.31+jitter,1.0)
				var pos := Vector2(x+1.5+sin(u*6.0+i)*1.5,lerpf(drop+maxf(h,0.0),68.0,u))
				draw_rect(Rect2(pos,Vector2(2.3,2.8+u*2.0)),Color(0.09,0.07,0.09,1.0-u*0.45))


func _ash(fall: float, tail: float, fading: float) -> void:
	var size := 0.18 + 0.82*smoothstep(0.0,0.92,fall)
	size *= 1.0 - 0.29*smoothstep(0.15,0.94,tail)
	var height := size * (1.0+0.12*sin(fall*PI))
	var pile := Rect2(40.0-40.0*size,69.0-69.0*height,80.0*size,80.0*height)
	draw_texture_rect(_cache["ash"],pile,false,Color(1,1,1,fading))
	if tail < 0.52:
		for i in 7:
			var pos := Vector2(40.0+(float((i*13)%35)-17.0)*size,68.0-float(2+(i*7)%8)*height)
			var heat := (1.0-smoothstep(0.0,0.52,tail))*(0.74+0.23*sin(i*3.0+tail*20.0))
			draw_circle(pos,1.9*size,Color(1,0.23,0.03,heat))
			draw_circle(pos,0.95*size,Color(1,0.83,0.23,heat))
	# 松散的灰屑先受冲击向两侧飞溅，随后被余热向上带走。
	for i in 24:
		var age := ((fall-1.0)*0.42+tail+0.17-float((i*7+_seed)%17)*0.022)/0.78
		if age <= 0.0 or age >= 1.0:
			continue
		var side := float((i*13)%39)-19.0
		var x := 40.0+side*(0.74+1.18*age)+age*10.0+sin(age*6.0+i)*3.0
		var y := 65.0-sin(age*PI)*(5.0+float(i%4)*3.0)-age*float((i*7)%44)
		var piece := Vector2(x,y)
		var color := Color("#28222b") if i%3!=0 else Color("#a89e9a")
		color.a = 1.0-smoothstep(0.40,0.96,age)
		draw_line(piece,piece+Vector2.from_angle(i+age*9.0)*3.2,color,1.9,true)
