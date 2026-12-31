extends RefCounted
const TEXT := Color("#eaf2f6")
const DIM := Color("#a5bcc8")
const GREEN := Color("#78e1b3")
const GOLD := Color("#ffcb72")
const PANEL := Color("#1a282f")
const SOFT := Color("#243740")
const DARK := Color("#111c22")
const LINE := Color("#344852")


static func mobile() -> bool:
	return OS.has_feature("android") or "--mobile-preview" in OS.get_cmdline_user_args()


static func place(parent:Node,node:Control,x:float,y:float,w:float,h:float) -> void:
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)


static func style(bg:Color,radius:=5,border:=Color.TRANSPARENT) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(radius)
	st.set_border_width_all(1 if border.a>0 else 0)
	st.border_color = border
	st.content_margin_left = 4
	st.content_margin_right = 4
	st.content_margin_top = 1
	st.content_margin_bottom = 1
	return st


static func box(parent:Node,x:float,y:float,w:float,h:float,c:Color,r:=0) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel",style(c,r))
	place(parent,p,x,y,w,h)
	return p


static func label(parent:Node,value:String,x:float,y:float,w:float,h:float,px:=14,color:=TEXT,center:=false) -> Label:
	var node := Label.new()
	node.text = value
	node.clip_text = true
	node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size",px)
	node.add_theme_color_override("font_color",color)
	place(parent,node,x,y,w,h)
	return node


static func paint(button:Button,mode:int) -> void:
	var fill:Color = [SOFT,GREEN,Color("#25473e"),Color.TRANSPARENT,Color("#482f34"),GOLD][mode]
	var ink:Color = [TEXT,DARK,GREEN,DIM,Color("#ffa5a3"),DARK][mode]
	button.add_theme_stylebox_override("normal",style(fill))
	button.add_theme_stylebox_override("hover",style(SOFT.lightened(0.09) if mode==3 else fill.lightened(0.1),5,GREEN))
	button.add_theme_stylebox_override("pressed",style(GREEN.darkened(0.16)))
	button.add_theme_stylebox_override("disabled",style(DARK))
	button.add_theme_color_override("font_color",ink)
	button.add_theme_color_override("font_hover_color",ink if mode!=3 else TEXT)
	button.add_theme_color_override("font_pressed_color",DARK)


static func button(parent:Node,value:String,x:float,y:float,w:float,h:float,callback:Callable,mode:=0,tip:="",px:=14) -> Button:
	var b := Button.new()
	b.text = value
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",px)
	paint(b,mode)
	place(parent,b,x,y,w,h)
	if callback.is_valid():
		b.pressed.connect(callback)
	return b


static func input_style(edit:LineEdit) -> void:
	edit.add_theme_stylebox_override("normal",style(DARK,5,LINE))
	edit.add_theme_stylebox_override("focus",style(DARK,5,GREEN))
	edit.add_theme_color_override("font_color",TEXT)
	edit.add_theme_font_size_override("font_size",14)
	edit.select_all_on_focus = true
	edit.expand_to_text_length = false


static func number(parent:Node,x:float,y:float,w:float,minimum:float,maximum:float,step:float,initial:float,callback:Callable) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.value = initial
	spin.update_on_text_changed = false
	var field := spin.get_line_edit()
	input_style(field)
	field.add_theme_constant_override("minimum_character_width",2)
	place(parent,spin,x,y,w,27)
	spin.value_changed.connect(callback)
	return spin
