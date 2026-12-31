extends RefCounted
## 收发机与工坊其他机关共用 80 单位画布。数字直接画在屏幕上，缩略图无需字体。
const EDGE := "#201e2c"
const LIME := "#b7ff56"
const DIGITS := [
	"M-7 -3 C-7 -13 7 -13 7 -3 V3 C7 13 -7 13 -7 3Z",
	"M-5 -6 L1 -10 V10 M-5 10 H6",
	"M-7 -5 C-7 -12 7 -12 7 -5 C7 0 -4 4 -7 10 H7",
	"M-7 -9 Q-3 -11 3 -10 C9 -9 8 -1 1 0 C10 0 10 10 0 10 Q-4 10 -7 8",
	"M4 10 V-10 L-8 3 H8",
	"M6 -10 H-6 L-7 -1 C11 -6 11 10 0 10 Q-4 10 -7 8",
	"M5 -10 Q-7 -10 -7 3 C-7 13 7 12 7 4 C7 -3 -3 -4 -7 1",
	"M-7 -10 H7 L-3 10",
	"M0 0 C-9 0 -9 -10 0 -10 C9 -10 9 0 0 0 C10 0 10 10 0 10 C-10 10 -10 0 0 0",
	"M-5 10 Q7 10 7 -3 C7 -13 -7 -12 -7 -4 C-7 3 3 4 7 -1",
]


static func is_radio(key: String) -> bool:
	if key.length() != 5 or not (key.begins_with("tx_") or key.begins_with("rx_")):
		return false
	var band := key.substr(3).to_int()
	return band >= 1 and band <= 16 and "%02d" % band == key.substr(3)


static func state(info: Dictionary) -> Vector2i:
	return Vector2i(int(bool(info.get("active",false))),int(not str(info.get("error","")).is_empty()))


static func _path(d: String, fill: String, stroke := "none", width := 1.0) -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [d,fill,stroke,width]


static func _glyph(digit: int, x: int) -> String:
	return '<g transform="translate(%d 48)">' % x + _path(DIGITS[digit],"none","#ffffec",5.3) + '</g>'


static func _tower(active: bool) -> String:
	var waves := "M16 5 Q7 14 16 23 M26 8 Q20 14 26 20 M54 8 Q60 14 54 20 M64 5 Q73 14 64 23"
	var s := _path(waves,"none",EDGE,8.2)
	s += _path(waves,"none",LIME if active else "#ffbf32",4.0)
	s += _path("M32 29 L38 12 H42 L48 29Z","url(#steel)",EDGE,3.0)
	s += '<circle cx="40" cy="12" r="8.4" fill="%s" stroke="%s" stroke-width="3"/>' % [LIME if active else "#ff7727",EDGE]
	s += '<ellipse cx="37.5" cy="9.5" rx="3.2" ry="2.2" fill="#fff6ca"/>'
	return s


static func _dish(active: bool) -> String:
	var s := _path("M34 30 L44 16 L56 30Z","url(#steel)",EDGE,3.0)
	s += _path("M11 22 C29 42 60 28 58 4Z","#2bb9ce",EDGE,3.0)
	s += _path("M27 28 Q47 31 54 13","none","#bcfff2",3.0)
	s += '<ellipse cx="34.5" cy="13" rx="25.4" ry="6.2" transform="rotate(-21 34.5 13)" fill="#235272" stroke="%s" stroke-width="3"/>' % EDGE
	s += _path("M14 23 Q31 23 56 7","none","#bcfff2",2.5)
	s += _path("M39 17 L27 7","none",EDGE,6.5)
	s += _path("M39 16 L27 6","none","#f7ffe3",2.6)
	s += '<circle cx="26" cy="7.5" r="5.7" fill="%s" stroke="%s" stroke-width="2.6"/>' % [LIME if active else "#64efff",EDGE]
	if active:
		var wave := "M9 4 Q7 8 11 12 M16 5 L17 8"
		s += _path(wave,"none",EDGE,6.2) + _path(wave,"none",LIME,3.6)
	return s


static func _housing(tx: bool, active: bool, band: int) -> String:
	var color := "#ff9321" if tx else "#24d6ec"
	var trim := "#ffe781" if tx else "#a7fff4"
	var shade := "#a5471a" if tx else "#1479a5"
	var s := _path("M6 46 H74 V65 L66 74 H14 L6 65Z","url(#iron)",EDGE,3.0)
	if tx:
		s += _path("M5 37 L14 26 H66 L75 37 V60 L68 68 H12 L5 60Z",color,EDGE,3.0)
		s += _path("M8 44 V38 L16 29 H64 L71 37","none",trim,3.3)
	else:
		s += '<rect x="5" y="26" width="70" height="42" rx="15" fill="%s" stroke="%s" stroke-width="3"/>' % [color,EDGE]
		s += _path("M8 45 Q8 29 20 29 H60 Q68 29 71 38","none",trim,3.3)
	s += _path("M9 58 L15 65 H65 L71 58","none",shade,3.5)
	for x in [10,70]:
		s += _path("M%d 45 v8" % x,"none",shade,3.0)
	var screen := "#16352b" if active else "#162439"
	var border := LIME if active else EDGE
	s += '<rect x="15" y="31" width="50" height="34" rx="7" fill="%s" stroke="%s" stroke-width="3"/>' % [screen,border]
	s += _path("M19 38 Q19 35 23 35 H57","none","#6b8293",1.6)
	if band < 10:
		s += _glyph(band,40)
	else:
		s += _glyph(1,29) + _glyph(band-10,51)
	s += _path("M26 71 H54","none",EDGE,7.6)
	s += _path("M26 71 H54","none",LIME if active else "#546678",4.7)
	return s


static func body(key: String, radio_state: Vector2i) -> String:
	var tx := key.begins_with("tx_")
	var active := radio_state.x > 0
	var art := '<ellipse cx="42" cy="70" rx="35" ry="8" fill="#140f27" opacity=".32"/>'
	art += _tower(active) if tx else _dish(active)
	art += _housing(tx,active,key.substr(3).to_int())
	if radio_state.y > 0:
		art += _path("M66 3 L78 25 H54Z","#ed4530",EDGE,2.8)
		art += _path("M66 11 V16 M66 21 V21.2","none","#fffde8",3.6)
	return art
