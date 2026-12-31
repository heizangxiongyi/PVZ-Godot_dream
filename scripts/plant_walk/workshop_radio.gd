extends RefCounted
## 档位只属于无线设备。与开关、门的金蓝编号及布线层分开。
const Props := preload("res://scripts/plant_walk/workshop_props.gd")
const Art := preload("res://scripts/plant_walk/workshop_radio_art.gd")
const TX := Color("#ffbf64")
const RX := Color("#78ebff")
const GOOD := Color("#cdff86")
const BAD := Color("#ff7063")
const TILE := 80
const DIRECTIONS := [Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN]
var bar: HBoxContainer
var selected := "tx_01"
var devices: Array[Button] = []
var bands: Array[Button] = []
var _hud


static func is_radio(key: String) -> bool:
	return Art.is_radio(key)


static func title(key: String) -> String:
	return "信号产生器" if key.begins_with("tx_") else "信号接收器"


func build(hud) -> void:
	_hud = hud
	bar = hud._strip(true,52,38)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation",4)
	hud._action(bar,"机关栏","parts_exit")
	for prefix in ["tx_","rx_"]:
		var device: Button = hud._button(bar,title(prefix),_pick.bind(prefix))
		device.custom_minimum_size = Vector2(131,37)
		device.add_theme_constant_override("icon_max_width",32)
		device.add_theme_font_size_override("font_size",15)
		device.toggle_mode = true
		device.tooltip_text = "放在压板或开关的上、下、左、右一格" if prefix=="tx_" else "放在门的上、下、左、右一格"
		devices.append(device)
	hud._label(bar," 档位",15,GOOD)
	for band in range(1,17):
		var btn: Button = hud._button(bar,str(band),_tune.bind(band))
		btn.custom_minimum_size = Vector2(29,34)
		btn.toggle_mode = true
		btn.tooltip_text = "选择 %d 档，再点地图放置或改档" % band
		btn.add_theme_stylebox_override("normal",hud._style(Color("#203832"),Color("#56765f"),3))
		btn.add_theme_stylebox_override("hover",hud._style(Color("#436451"),GOOD,3))
		btn.add_theme_stylebox_override("pressed",hud._style(Color("#bdec80"),Color("#efffbe"),3))
		btn.add_theme_color_override("font_pressed_color",Color("#173629"))
		btn.add_theme_color_override("font_hover_pressed_color",Color("#173629"))
		bands.append(btn)
	hud._action(bar,"无线说明","radio_help")
	select_key(selected)


func _pick(prefix: String) -> void:
	_hud.choose(prefix+selected.right(2))


func _tune(band: int) -> void:
	_hud.choose(selected.left(3)+("%02d" % band))


func shift_band(delta: int) -> void:
	_tune(wrapi(int(selected.right(2))+delta,1,17))


func select_key(key: String) -> void:
	selected = key
	var band := int(key.right(2))
	for i in 2:
		var device := devices[i]
		var prefix := "tx_" if i == 0 else "rx_"
		var tint := TX if i == 0 else RX
		device.icon = Props.icon(prefix+key.right(2))
		device.add_theme_color_override("font_color",tint)
		device.add_theme_stylebox_override("pressed",_hud._style(Color("#694320") if i==0 else Color("#145265"),tint,9))
		device.set_pressed_no_signal(key.begins_with(prefix))
	for i in bands.size():
		bands[i].set_pressed_no_signal(i+1==band)


static func describe(info: Dictionary, editing: bool) -> String:
	var name := "产生器" if info.tx else "接收器"
	var label := "%s · %d 档    " % [name,info.band]
	if not info.error.is_empty():
		return label+info.error
	if editing:
		return label+("对应 %d 个接收器" if info.tx else "对应 %d 个产生器") % info.peers.size()
	var state := "正在发射" if info.tx else "已收到信号"
	return label+(state if info.active else "待机")


static func _frame(canvas: Node2D, pos: Vector2i, color: Color, width: float) -> void:
	var rect := Rect2(pos*TILE,Vector2.ONE*TILE).grow(-1)
	for corner in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,1)]:
		var point: Vector2 = rect.position+corner*rect.size
		var axis: Vector2 = Vector2.ONE-corner*2
		var corners := PackedVector2Array([point+Vector2(19*axis.x,0),point,point+Vector2(0,19*axis.y)])
		canvas.draw_polyline(corners,Color("#16231dc9"),width*3.0,true)
		canvas.draw_polyline(corners,color,width*1.45,true)


static func _compatible(key: String, tx: bool) -> bool:
	return (key.begins_with("plate") or key.begins_with("lever")) if tx else key.begins_with("gate")


# 在编辑器标出四个可感应的格子和同档设备，避免跨屏连线遮住地图。
func guide(canvas: Node2D, objects: Dictionary, rules, hover: Vector2i, bounds: Rect2i, width: float) -> void:
	var current: String = objects.get(hover,"")
	var focus := current if is_radio(current) else selected
	var tx := focus.begins_with("tx_")
	var accent := TX if tx else RX
	for at: Vector2i in objects:
		var key: String = objects[at]
		if not is_radio(key):
			continue
		var info: Dictionary = rules.radio_at(at)
		if info.is_empty():
			continue
		if not info.error.is_empty():
			canvas.draw_circle(Vector2(at*TILE)+Vector2(65,14),10,Color("#361827"))
			canvas.draw_circle(Vector2(at*TILE)+Vector2(65,14),7,BAD)
		if key.right(2)==focus.right(2):
			var tint := TX if info.tx else RX
			_frame(canvas,at,tint,width)
			for pos: Vector2i in info.neighbors:
				var mid := Vector2(at+pos)*TILE*0.5+Vector2.ONE*TILE*0.5
				canvas.draw_circle(mid,7,Color("#102329"))
				canvas.draw_circle(mid,4.5,GOOD)
	if not bounds.has_point(hover):
		return
	for dir: Vector2i in DIRECTIONS:
		var pos := hover+dir
		if not bounds.has_point(pos):
			continue
		if _compatible(objects.get(pos,""),tx):
			_frame(canvas,pos,GOOD,width)
			continue
		var center := Vector2(pos*TILE)+Vector2.ONE*TILE*0.5
		canvas.draw_rect(Rect2(pos*TILE,Vector2.ONE*TILE).grow(-5),Color(accent,0.12))
		if not objects.has(pos):
			canvas.draw_circle(center,9,Color("#142c28bd"))
			canvas.draw_circle(center,5,accent)
