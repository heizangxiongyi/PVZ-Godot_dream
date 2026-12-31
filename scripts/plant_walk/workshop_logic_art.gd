extends RefCounted
## 逻辑芯片采用工坊的钢制底座。左侧箭头读线，右侧箭头送电。
## 图案用路径绘制，缩成工具栏小图标时也不依赖字体。
const KEYS := [
	"and_g", "or_g", "not_g", "delay_g", "count_g", "latch_g",
	"and_b", "or_b", "not_b", "delay_b", "count_b", "latch_b",
]
const EDGE := "#222030"
const GLASS := "#142132"


static func state(key: String, info: Dictionary) -> Vector4i:
	# 只保存能改变显示的档位，输入数量和错误文字不会占用额外的纹理。
	var high := int(info.get("high",0))
	var total := int(info.get("total",0))
	var source := 0 if high == 0 else (1 if high < total else 2)
	var active := bool(info.get("active",false))
	var limit := _steps(key)
	var progress := clampi(int(info.get("value",0)),0,limit)
	return Vector4i(source,int(active),progress,int(not str(info.get("error","")).is_empty()))


static func _steps(key: String) -> int:
	if key.begins_with("delay_"):
		return 2
	if key.begins_with("count_"):
		return 3
	return 0


static func _path(d: String, fill: String, stroke := "none", width := 1.0) -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%s"/>' % [d,fill,stroke,width]


static func _case() -> String:
	var s := '<ellipse cx="42" cy="66" rx="35" ry="9" fill="#151327" opacity=".34"/>'
	s += _path("M7 19 L16 9 H64 L73 19 V61 L64 71 H16 L7 61Z","url(#iron)",EDGE,3.2)
	s += _path("M8 17 L17 7 H63 L72 17 V54 L63 64 H17 L8 54Z","url(#steel)",EDGE,2.6)
	s += _path("M10 25 V18 L18 9 H62 L69 17","none","#fffce0",2.4)
	s += _path("M11 51 V54 L18 61 H62 L69 54 V49","none","#3d5367",2.3)
	s += '<rect x="17" y="13" width="46" height="44" rx="9" fill="#263347" stroke="#e3eee2" stroke-width="2"/>'
	s += '<rect x="18" y="13" width="44" height="42" rx="8" fill="url(#iron)" stroke="#181d2d" stroke-width="2.8"/>'
	s += _path("M20 26 Q20 15 29 15 H52 Q60 15 60 24 V28 Q40 22 20 32Z","#516277")
	for x in [14,66]:
		for y in [16,55]:
			s += '<circle cx="%d" cy="%d" r="2.1" fill="#fff3bc" stroke="#51382d" stroke-width="1.4"/>' % [x,y]
	return s


static func _port(blue: bool, power: int, x: int) -> String:
	# 金色固定代表 1 号线，青色固定代表 2 号线。亮起时保留底色。
	var base := "#20c5ff" if blue else "#ffb41c"
	var rim := "#116b9c" if blue else "#b35a1d"
	var glow := "#a2faff" if blue else "#fff786"
	var s := '<g transform="translate(%d 36)">' % x
	s += _path("M-8 -13 L-4 -17 H4 L8 -13 V14 L5 18 H-5 L-8 14Z",rim,EDGE,2.5)
	s += _path("M-7 -13 L-4 -16 H4 L7 -13 V10 L4 14 H-4 L-7 10Z",base)
	s += _path("M-5 -10 V-12 L-3 -14 H3 L5 -12","none",glow,2.8)
	if power > 0:
		s += '<rect x="-6" y="-12" width="12" height="23" rx="4" fill="%s"/>' % glow
		s += _path("M-3 -9 L6 0 L-3 9Z",EDGE)
		s += _path("M-2 -6 L4 0 L-2 6Z","white")
	else:
		s += _path("M-3 -8 L5 0 L-3 8Z",GLASS)
	# 输入只满足一部分时，下方两枚小灯亮一枚。
	for i in 2:
		s += '<circle cx="%d" cy="12.5" r="2.3" fill="%s" stroke="%s" stroke-width="1"/>' % [-3+6*i,"#ffffcf" if power>i else rim,EDGE]
	return s + '</g>'


static func _symbol(key: String, lit: bool) -> String:
	var ink := "#edffae" if lit else "#fff3cf"
	match key.get_slice("_",0):
		"and":
			return _path("M52 46 L35 31 C28 24 37 18 42 23 C49 30 28 33 29 41 C30 50 45 50 51 34","none",ink,5.4)
		"or":
			return _path("M28 24 L39 31 L28 38 M28 45 H39 M45 28 L50 24 V45","none",ink,4.6)
		"not":
			return _path("M27 22 L45 34 L27 46Z",ink) + '<circle cx="49" cy="34" r="4.7" fill="%s" stroke="%s" stroke-width="3.5"/>' % [GLASS,ink]
		"delay":
			return '<circle cx="40" cy="34" r="12.2" fill="%s" stroke="%s" stroke-width="4.5"/>' % [GLASS,ink] + _path("M40 26 V34 L46 38","none",ink,4.2)
		"count":
			return _path("M36 23 L32 46 M48 23 L44 46 M29 30 H52 M27 39 H50","none",ink,4.7)
		"latch":
			var shackle := "M33 34 V28 C33 18 47 18 47 28 V34" if lit else "M33 34 V28 C33 18 47 18 47 26"
			var s := _path(shackle,"none",ink,4.5)
			s += '<rect x="28" y="31" width="24" height="17" rx="4" fill="%s"/>' % ink
			s += '<circle cx="40" cy="38" r="3.8" fill="%s"/>' % GLASS
			return s + _path("M40 38 V43","none",GLASS,4.0)
	return ""


static func _indicator(steps: int, filled: int) -> String:
	var s := ""
	var stride := 42.0 / float(steps)
	for i in steps:
		var x := 20.5 + stride*i
		var color := "#bcff59" if filled>i else "#384751"
		s += '<rect x="%s" y="57" width="%s" height="9" rx="3" fill="%s" stroke="%s" stroke-width="2.4"/>' % [x,stride-3.0,color,GLASS]
		if filled>i:
			s += _path("M%s 59.5 h%s" % [x+2.5,stride-8.0],"none","#ffffd8",2.0)
	return s


static func body(key: String, signal_state: Vector4i) -> String:
	var blue_in := key.ends_with("_b")
	var active := signal_state.y > 0
	var art := _case()
	if active:
		art += '<rect x="19" y="14" width="42" height="40" rx="7" fill="#21423b" stroke="#baff70" stroke-width="3.2"/>'
	art += _symbol(key,active)
	art += _port(blue_in,signal_state.x,10) + _port(not blue_in,signal_state.y*2,70)
	var steps := _steps(key)
	if steps > 0:
		art += _indicator(steps,signal_state.z)
	else:
		art += _indicator(1,signal_state.y)
	if signal_state.w > 0:
		art += _path("M65 2 L77 22 H53Z","#ea5538",EDGE,2.5)
		art += _path("M65 9 V14 M65 18 V18.2","none","#fffee0",3.2)
	return art
