extends Node2D
## 机关与编辑栏共享同一套 80 单位图形，首次使用时栅格化，行走时只更新变化的机关。
const Bush := preload("res://scripts/plant_walk/workshop_bush.gd")
const Bridge := preload("res://scripts/plant_walk/workshop_bridge.gd")
const LogicArt := preload("res://scripts/plant_walk/workshop_logic_art.gd")
const RadioArt := preload("res://scripts/plant_walk/workshop_radio_art.gd")
const TILE := 80
const RESOLUTION := 3.0
const MID := Vector2(40, 40)
const OUTLINE := "#352326"
const SHADOW := '<ellipse cx="43" cy="65" rx="34" ry="10" fill="#19132b" opacity=".28"/>'
static var _cache := {}
var _fixtures := {}
var _boxes := {}
var _bushes: Dictionary[Vector2i,Bush] = {}
var _bridges: Dictionary[Vector2i, Bridge] = {}
var _slide: Tween
var _in_editor := false


static func _ramp(id: String, top: String, bottom: String) -> String:
	return '<linearGradient id="%s" x1="0" y1="0" x2="0" y2="1"><stop stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [id,top,bottom]


static func _draw_svg(key: String, active: bool, body: String) -> Texture2D:
	var blue := key.ends_with("2")
	var top := "#93faff" if blue else "#fff588"
	var mid := "#25c6fc" if blue else "#ffbd25"
	var dark := "#12689b" if blue else "#bf5c1d"
	if active:
		top = "#f4ffc1"
		mid = "#8af263"
		dark = "#218946"
	var defs := _ramp("tone",top,mid) + _ramp("rim",mid,dark)
	defs += _ramp("steel","#d2e5df","#678091") + _ramp("iron","#526477","#233040")
	defs += _ramp("wood","#ffd467","#bc5a1d") + _ramp("grain","#a64f25","#68341e")
	defs += _ramp("stone","#fff2cd","#cd8b58") + _ramp("gold","#fff185","#ff9f14")
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><defs>' + defs + '</defs><g stroke-linejoin="round" stroke-linecap="round">' + body + '</g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg, RESOLUTION) != OK:
		push_error("无法绘制工坊机关 " + key)
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _path(d: String, fill: String, stroke: String = "none", width: float = 1.0) -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [d,fill,stroke,width]


static func _pin(x: int, y: int) -> String:
	return '<circle cx="%d" cy="%d" r="2" fill="#51362c"/><circle cx="%d" cy="%d" r="1.1" fill="#fff4c7"/>' % [x,y,x,y-1]


static func _number(key: String, x: int, y: int, scale: float = 1.0) -> String:
	var glyph := "M-4-4 L1-8 V8 M-4 8 H6" if key.ends_with("1") else "M-6-4 C-6-10 6-10 6-4 Q6 0 -6 8 H6"
	var badge := '<circle r="14" fill="url(#tone)" stroke="#2a1b21" stroke-width="2.2"/><circle r="11" fill="#27303d"/>'
	badge += _path(glyph, "none", "#fffce7", 3.6)
	return '<g transform="translate(%d %d) scale(%s)">%s</g>' % [x,y,scale,badge]


static func _raft() -> String:
	# 单格默认沿东西向通行。纵向只旋转桥面，保留世界空间的投影和水花。
	var art := _path("M0 12 Q8 7 14 10 L68 10 Q75 8 80 13 V71 Q68 76 55 73 L20 73 Q8 77 0 72Z","#092447")
	art += _path("M0 13 Q12 10 27 12 H78 M1 70 H25 Q47 74 60 70 H79","none","#83fff3",2.3)
	# 横梁上的橘色防撞浮筒，保留浅色反光带。
	for y in [6,58]:
		for x in [3,43]:
			art += '<g transform="translate(%d %d)">' % [x,y]
			art += '<rect x="0" y="0" width="34" height="16" rx="7" fill="#ed6c31" stroke="#392833" stroke-width="2"/>'
			art += _path("M4 13 H30","none","#963f26",3)
			art += _path("M9 1 V15 M25 1 V15","none","#fff2cc",5)
			art += _path("M4 4 H30","none","#ffbe84",1.6) + '</g>'
	art += _path("M0 15 H80 V65 H0Z","url(#grain)","#42262a",2)
	# 五块略有高低差的榫接木板，边缘正好拼接相邻的桥。
	for i in 5:
		art += '<g transform="translate(%d %d)">' % [i * 16, [0,1,0,-1,0][i]]
		art += _path("M1 16 L3 14 H13 L15 16 V62 L13 65 H3 L1 63Z","url(#wood)" if i%2==0 else "url(#stone)","#582718",1.8)
		art += _path("M3 57 V18 L5 16 H13","none","#ffe7a6",1.6)
		art += _path("M4 62 H12 L14 60 V18","none","#a75523",1.8)
		art += _path("M6 27 Q10 34 6 45 V51 M10 45 Q12 40 10 35" if i%2 == 0 else "M7 33 V47 M11 30 Q9 33 11 39","none","#c17b39",1.2)
		for y in [24,56]:
			art += '<circle cx="8" cy="%d" r="2.2" fill="url(#steel)" stroke="#572a21" stroke-width="1.1"/>' % y
		art += '</g>'
	for y in [17,63]:
		art += '<g transform="translate(0 %d)">' % y
		art += _path("M0 0 H80","none","#492523",6)
		art += _path("M0 0 H80","none","#ffdc83",3.4)
		for i in range(2,80,8):
			art += _path("M%d -1.6 l3 3.2" % i,"none","#a06127",1.4)
		art += '</g>'
	return art


static func _crate() -> String:
	var art := SHADOW + _path("M8 22 L16 6 H64 L72 22 V68 L68 72 H12 L8 68Z","url(#grain)",OUTLINE,3)
	art += _path("M9 22 L17 7 H63 L71 22Z","url(#wood)",OUTLINE,1.8)
	art += _path("M15 14 H65 M13 19 H67 M29 7 L27 21 M51 7 L53 21","none","#934b23",1.4)
	art += _path("M17 8 H63 M15 15 H65","none","#ffdf95",1.5)
	art += _path("M10 23 H70 V69 H10Z","url(#wood)",OUTLINE,1.7)
	art += _path("M17 31 H63 V62 H17Z","url(#grain)","#6a341c",2)
	art += _path("M17 40 H63 M17 52 H63","none","#552517",2)
	art += _path("M17 42 H63 M17 54 H63 M19 35 H25 M53 57 H60","none","#bb6731",1.5)
	art += _path("M13 64 L67 27 M13 27 L67 64","none","#592a18",10)
	art += _path("M13 64 L67 27 M13 27 L67 64","none","#d88732",6)
	art += _path("M12 62 L65 26 M15 26 L68 62","none","#ffe096",1.8)
	art += _path("M11 24 H69 M11 25 V67 M21 64 H33 M48 26 H61","none","#ffde8a",1.7)
	for x in [14,66]:
		for y in [27,65]:
			art += _pin(x,y)
	return art


static func _plinth() -> String:
	var art := SHADOW + _path("M4 43 L12 22 H68 L76 43 V60 L69 68 H11 L4 60Z","url(#iron)",OUTLINE,3)
	art += _path("M4 43 L12 22 H68 L76 43 L69 56 H11Z","url(#steel)","#263245",2)
	art += _path("M8 44 L14 25 H66 L72 44 M14 55 H66","none","#f6fff3",1.6)
	art += _path("M16 62 H64","none","#172227",6)
	art += _path("M17 61 H63","none","url(#tone)",3)
	for x in [11,69]:
		art += _pin(x,46)
	return art


static func _plate(key: String, active: bool) -> String:
	var art := _path("M13 32 L20 16 H60 L67 32 V43 L60 50 H20 L13 43Z","url(#rim)",OUTLINE,2.3)
	art += _path("M13 32 L20 15 H60 L67 32 L60 41 H20Z","url(#tone)",OUTLINE,1.8)
	art += _path("M16 31 L22 17 H58 L64 31","none","#fffbd5",2)
	art += _path("M19 31 L23 27 M57 31 L61 27","none","#39252c",2.4)
	if active:
		art += _path("M30 28 L37 34 L50 21","none","#245648",5)
	else:
		art += _number(key,40,27,1.12)
	return art


static func _lever_base() -> String:
	var art := _plinth()
	art += _path("M19 39 Q16 30 25 29 H55 Q64 30 61 39 L57 44 H23Z","url(#iron)",OUTLINE,2.5)
	art += _path("M25 41 H55","none","#192030",6)
	art += _path("M25 28 H55","none","#fff4bc",1.6)
	return art


static func _handle() -> String:
	var art := _path("M40 39 V16","none",OUTLINE,10)
	art += _path("M40 39 V16","none","#718699",6)
	art += _path("M38 37 V19","none","#e9ffff",2.5)
	art += '<circle cx="40" cy="13" r="10" fill="url(#rim)" stroke="#372529" stroke-width="2.4"/><ellipse cx="37" cy="9" rx="4" ry="2.5" fill="#fff8d6"/>'
	return art


static func _gate_frame(active: bool) -> String:
	var art := SHADOW + _path("M3 65 H77 L72 74 H8Z","url(#iron)",OUTLINE,2)
	art += _path("M16 69 H64","none","url(#tone)",3)
	var post := _path("M4 16 H15 V64 H4Z","url(#stone)",OUTLINE,2.4)
	post += _path("M5 19 V62 M5 34 H14 M5 49 H14","none","#f6dfac",1.8)
	post += _path("M5 32 H14 M5 47 H14","none","#9e6845",1.6)
	post += _path("M2 59 H17 L18 70 H1Z","url(#steel)",OUTLINE,2)
	post += _path("M1 19 L4 9 H15 L18 19 V23 H1Z","url(#steel)",OUTLINE,2)
	post += '<circle cx="9.5" cy="13" r="6.5" fill="url(#rim)" stroke="#312327" stroke-width="2"/><circle cx="8" cy="11" r="2.5" fill="white"/>'
	art += post + '<g transform="translate(80 0) scale(-1 1)">' + post + '</g>'
	if active:
		art += _path("M27 66 L40 58 L53 66","none","#d6ff9b",3)
	return art


static func _bars(key: String) -> String:
	var art := ""
	for x in [21,33,47,59]:
		art += '<g transform="translate(%d 0)">' % x
		art += _path("M-2.8 17 L0 9 L2.8 17 V55 L0 65 L-2.8 55Z","url(#steel)",OUTLINE,1.9)
		art += _path("M-1 19 V54","none","#f4fff5",1.4) + '</g>'
	for y in [20,47]:
		art += '<rect x="14" y="%d" width="52" height="9" rx="2" fill="url(#rim)" stroke="#38282b" stroke-width="2"/>' % y
		art += _pin(21,y+5) + _pin(59,y+5)
	return art + _number(key,40,37,1.2)


static func _goal_base() -> String:
	var art := SHADOW + '<ellipse cx="40" cy="60" rx="28" ry="12" fill="url(#grain)" stroke="#432934" stroke-width="2.8"/>'
	art += '<ellipse cx="40" cy="56" rx="28" ry="11" fill="url(#gold)" stroke="#432934" stroke-width="2.3"/><ellipse cx="40" cy="55" rx="21" ry="6.5" fill="#955021"/>'
	art += _path("M26 61 H53","none","#fffad0",2)
	return art


static func _star() -> String:
	var art := _path("M40 4 L49 20 L68 23 L54 37 L57 55 L40 47 L23 55 L26 37 L12 23 L31 20Z","url(#gold)","#623017",3.4)
	art += _path("M40 8 L48 23 L63 25 L51 36 L54 51 L40 44 L26 51 L29 36 L17 25 L32 23Z","none","#fff89f",2)
	art += _path("M40 9 L40 32 L32 22Z M40 32 L52 35 L54 51Z M40 32 L25 51 L40 43Z M40 32 L49 22 L63 24Z","#f5991d")
	art += _path("M39 10 L33 23 L19 25 M32 28 L30 29","none","#fffce3",2)
	art += _path("M60 2 L62 9 L69 11 L62 13 L60 20 L58 13 L51 11 L58 9Z M10 38 L12 43 L17 45 L12 47 L10 52 L8 47 L3 45 L8 43Z","#fffed3","#bd7727",1)
	return art


static func _flag() -> String:
	var art := SHADOW + _path("M20 67 V10","none",OUTLINE,7)
	art += _path("M19 66 V10","none","#ffe09b",3)
	art += _path("M22 12 C36 1 46 23 66 9 L59 26 L66 41 C49 52 39 32 22 42Z","#68c947",OUTLINE,2.8)
	art += _path("M29 18 C43 18 45 28 60 18","none","#ddff99",2.5)
	art += _path("M37 21 L37 36 L50 29Z","#f5ffcb",OUTLINE,1.5)
	return art


static func _image(key: String, part: String, active: bool = false) -> Texture2D:
	var id := key + part + str(active)
	if _cache.has(id):
		return _cache[id]
	var svg := ""
	match part:
		"base":
			if key.begins_with("gate"):
				svg = _gate_frame(active)
			elif key.begins_with("lever"):
				svg = _lever_base()
			elif key.begins_with("plate"):
				svg = _plinth()
			elif key == "goal":
				svg = _goal_base()
		"face":
			if key.begins_with("gate"):
				svg = _bars(key)
			elif key.begins_with("lever"):
				svg = _handle()
			elif key.begins_with("plate"):
				svg = _plate(key,active)
			elif key == "goal":
				svg = _star()
		"label":
			svg = _number(key,40,51,0.95)
		"icon":
			if key == "box":
				svg = _crate()
			elif key == "bridge":
				svg = _raft()
			elif key == "goal":
				svg = _goal_base() + _star()
			elif key.begins_with("plate"):
				svg = _plinth() + _plate(key,false)
			elif key.begins_with("gate"):
				svg = _gate_frame(false) + _bars(key)
			elif key.begins_with("lever"):
				svg = _lever_base() + '<g transform="rotate(-38 40 40)">' + _handle() + '</g>' + _number(key,40,51,0.95)
			else:
				svg = _flag()
	_cache[id] = _draw_svg(key,active,svg)
	return _cache[id]


static func _logic_image(key: String, state: Vector4i) -> Texture2D:
	var id := key + str(state)
	if not _cache.has(id):
		_cache[id] = _draw_svg(key,false,LogicArt.body(key,state))
	return _cache[id]


static func _radio_image(key: String, state: Vector2i) -> Texture2D:
	var id := key + str(state)
	if not _cache.has(id):
		_cache[id] = _draw_svg(key,false,RadioArt.body(key,state))
	return _cache[id]


static func icon(key: String) -> Texture2D:
	if key in ["bush","dry_bush"]:
		return Bush.icon(key)
	if RadioArt.is_radio(key):
		return _radio_image(key,Vector2i.ZERO)
	if key in LogicArt.KEYS:
		return _logic_image(key,Vector4i.ZERO)
	return _image(key,"icon")


func _piece(key: String, cell: Vector2i, front: bool) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = key
	sprite.position = Vector2(cell * TILE) + MID
	sprite.z_index = 2 + 2 * cell.y + int(front)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.scale = Vector2.ONE / RESOLUTION
	add_child(sprite)
	return sprite


func _fixture(key: String, cell: Vector2i) -> Sprite2D:
	var base := _piece(key,cell,false)
	base.set_meta("kind",key)
	if key in LogicArt.KEYS or RadioArt.is_radio(key):
		return base
	var face := Sprite2D.new()
	face.name = "Face"
	base.add_child(face)
	if key.begins_with("lever"):
		var label := Sprite2D.new()
		label.texture = _image(key,"label")
		base.add_child(label)
	if key == "goal" and not _in_editor:
		var bob := face.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		bob.tween_property(face,"position:y",-4.0*RESOLUTION,0.68)
		bob.tween_property(face,"position:y",0.0,0.68)
	return base


func _state(base: Sprite2D, key: String, active: bool, duration: float) -> void:
	if base.has_meta("active") and base.get_meta("active") == active:
		return
	var animate := duration > 0.0 and base.has_meta("active")
	base.set_meta("active",active)
	base.texture = _image(key,"base",active)
	var face: Sprite2D = base.get_node("Face")
	face.texture = _image(key,"face",active)
	if key == "goal":
		if active:
			face.scale = Vector2.ONE * 1.23
		else:
			face.scale = Vector2.ONE
		return
	var old: Tween = base.get_meta("animation") if base.has_meta("animation") else null
	if old != null and old.is_valid():
		old.kill()
	var rotation_target := 0.0
	var scale_target := Vector2.ONE
	var target := Vector2.ZERO
	if key.begins_with("gate"):
		# 闸栅收进门槛下，边柱保留作为通路标记。
		if active:
			target.y = 30 * RESOLUTION
			scale_target.y = 0.0
	elif key.begins_with("lever"):
		rotation_target = 38.0 if active else -38.0
	elif active:
		target.y = 5 * RESOLUTION
	if animate:
		var tween := face.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		base.set_meta("animation",tween)
		var length := minf(duration,0.23)
		tween.tween_property(face,"position",target,length)
		tween.tween_property(face,"rotation_degrees",rotation_target,length)
		tween.tween_property(face,"scale",scale_target,length)
	else:
		face.position = target
		face.rotation_degrees = rotation_target
		face.scale = scale_target


func _sync_bridges(bridges: Dictionary, boxes: Dictionary, seconds: float) -> void:
	# 先从旧箱子层取走被消耗的那只，剩余箱子按原逻辑移动或触发压板。
	for cell: Vector2i in _bridges.keys():
		var bridge: Bridge = _bridges[cell]
		if bridges.get(cell,Vector2i.ZERO) != bridge.direction:
			_bridges.erase(cell)
			bridge.free()
		elif seconds <= 0.0:
			bridge.settle()
	for cell: Vector2i in bridges:
		if _bridges.has(cell):
			continue
		var dir: Vector2i = bridges[cell]
		var start := cell - dir
		var cargo: Sprite2D
		if seconds > 0.0 and _boxes.has(start) and not boxes.has(start):
			cargo = _boxes[start]
			_boxes.erase(start)
		var bridge := Bridge.new()
		_bridges[cell] = bridge
		add_child(bridge)
		bridge.place(cell,dir,icon("bridge"),cargo,seconds)


func _sync_boxes(boxes: Dictionary, seconds: float) -> void:
	if _slide != null and _slide.is_valid():
		_slide.kill()
	var moving: Sprite2D
	for cell: Vector2i in _boxes.keys():
		var sprite: Sprite2D = _boxes[cell]
		sprite.position = Vector2(cell * TILE) + MID
		if not boxes.has(cell):
			_boxes.erase(cell)
			if seconds > 0.0 and moving == null:
				moving = sprite
			else:
				sprite.free()
	for cell: Vector2i in boxes:
		if _boxes.has(cell):
			continue
		if moving != null:
			_boxes[cell] = moving
			moving.z_index = 3 + 2 * cell.y
			_slide = moving.create_tween()
			_slide.tween_property(moving,"position",Vector2(cell*TILE) + MID,seconds)
			moving = null
		else:
			var sprite := _piece("box",cell,true)
			sprite.texture = icon("box")
			_boxes[cell] = sprite
	if moving != null:
		moving.free()


func sync(objects: Dictionary, rules, editing: bool, seconds: float = 0.0) -> void:
	var display_only := editing or rules == null
	var boxes := {}
	for cell: Vector2i in _bushes.keys():
		var shrub := _bushes[cell]
		if objects.get(cell,"") != shrub.get_meta("kind"):
			_bushes.erase(cell)
			shrub.free()
	for cell: Vector2i in _fixtures.keys():
		var base: Sprite2D = _fixtures[cell]
		if display_only != _in_editor or objects.get(cell,"") != base.get_meta("kind"):
			_fixtures.erase(cell)
			base.free()
	_in_editor = display_only
	for cell: Vector2i in objects:
		var key: String = objects[cell]
		if key == "box":
			boxes[cell] = true
			continue
		if key in ["bush","dry_bush"]:
			if not _bushes.has(cell):
				var shrub := Bush.new()
				shrub.position = Vector2(cell*TILE)+MID
				shrub.z_index = 2 + cell.y*2
				shrub.set_meta("kind",key)
				add_child(shrub)
				shrub.setup(key)
				_bushes[cell] = shrub
			if display_only:
				_bushes[cell].sync(-1.0,1.0,false)
			else:
				_bushes[cell].sync(rules.burning.get(cell,-1.0),rules.burn_duration(cell),rules.ashes.has(cell))
			continue
		if not _fixtures.has(cell):
			_fixtures[cell] = _fixture(key,cell)
		if RadioArt.is_radio(key):
			var radio := Vector2i.ZERO if display_only else RadioArt.state(rules.radio_at(cell))
			var device: Sprite2D = _fixtures[cell]
			if not device.has_meta("radio_state") or device.get_meta("radio_state") != radio:
				device.set_meta("radio_state",radio)
				device.set_meta("active",radio.x > 0)
				device.texture = _radio_image(key,radio)
			continue
		if key in LogicArt.KEYS:
			# 编辑时规则对象可能仍指向上一次试玩，固定显示未通电的工具栏图标。
			var state := Vector4i.ZERO if display_only else LogicArt.state(key,rules.logic_at(cell))
			var base: Sprite2D = _fixtures[cell]
			if not base.has_meta("signal_state") or base.get_meta("signal_state") != state:
				base.set_meta("signal_state",state)
				base.set_meta("active",state.y > 0)
				base.texture = _logic_image(key,state)
			continue
		var active := false
		if not display_only:
			if key.begins_with("gate"):
				active = rules.gate_open(cell)
			elif key == "goal":
				active = rules.won
			else:
				active = rules.pressed(cell)
		_state(_fixtures[cell],key,active,seconds)
	var targets: Dictionary = boxes if display_only else rules.boxes
	var bridges: Dictionary = {} if display_only else rules.bridges
	_sync_bridges(bridges,targets,seconds)
	_sync_boxes(targets,seconds)


func fire_progress(rules) -> void:
	for pos: Vector2i in rules.burning:
		_bushes[pos].sync(rules.burning[pos],rules.burn_duration(pos),false)


func update_bushes(rules) -> void:
	for pos: Vector2i in _bushes:
		_bushes[pos].sync(rules.burning.get(pos,-1.0),rules.burn_duration(pos),rules.ashes.has(pos))
