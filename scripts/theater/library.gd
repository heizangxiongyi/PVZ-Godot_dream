extends Control
const UI := preload("res://scripts/theater/ui.gd")
const Film := preload("res://scripts/theater/project.gd")
const Actor := preload("res://scripts/theater/actor.gd")
const TABS := ["植物","僵尸","背景","地块","道具","特效","声音"]
signal request(kind:String,asset:String)
var tabs := []
var content:Control
var scroll:ScrollContainer
var tab := -1
var brushes := {}
var _pan_y := 0.0
var _pan_scroll := 0
var _panning := false


func _ready() -> void:
	UI.box(self,0,0,192,350,UI.PANEL)
	for i in TABS.size():
		var width := 59 if i<3 else 45
		tabs.append(UI.button(self,TABS[i],8+(i if i<3 else i-3)*width,8 if i<3 else 38,width-2,27,choose.bind(i),0,"",13))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.place(self,scroll,5,73,186,272)
	content = Control.new()
	scroll.add_child(content)
	if UI.mobile():
		content.mouse_filter = MOUSE_FILTER_PASS
		scroll.scroll_deadzone = 8
		if not DisplayServer.is_touchscreen_available():
			scroll.gui_input.connect(_preview_scroll)
	choose(0)


# 桌面触屏预览时，ScrollContainer 不一定能检测到物理触摸屏。
func _preview_scroll(event:InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pan_y = event.position.y
			_pan_scroll = scroll.scroll_vertical
		elif _panning:
			scroll.propagate_notification(NOTIFICATION_SCROLL_END)
		_panning = false
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		var delta_y:float = _pan_y-event.position.y
		if not _panning:
			if absf(delta_y)<=scroll.scroll_deadzone:return
			_panning = true
			scroll.propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		scroll.scroll_vertical = _pan_scroll+roundi(delta_y)


func choose(index:int) -> void:
	if index==tab:return
	tab = index
	for i in tabs.size():
		UI.paint(tabs[i],2 if i==index else 3)
	for node in content.get_children():
		node.free()
	brushes.clear()
	scroll.scroll_vertical = 0
	request.emit("brush","")
	var offset := 0
	if index in [2,4,6]:
		var title:String = {2:"+  导入背景图片",4:"+  导入图片道具",6:"+  导入配音 / 音乐"}[index]
		UI.button(content,title,4,0,164,30,request.emit.bind("file",["background","prop","audio"][[2,4,6].find(index)]),2)
		offset = 36
	if index==3:
		if UI.mobile():
			brushes["@erase"] = UI.button(content,"橡皮擦",4,0,80,31,request.emit.bind("brush","@erase"))
			UI.button(content,"完成",89,0,80,31,request.emit.bind("brush",""),2)
			offset = 36
		else:
			UI.label(content,"选地块涂抹 · 右键擦除",3,0,172,24,13,UI.DIM,true)
			offset = 28
	var catalog:Dictionary = [Actor.ITEMS,Actor.ITEMS,Film.SCENES,Film.Ground.TYPES,Film.PROPS,Film.Effects.ITEMS,Film.SOUNDS][index]
	var count := 0
	for id:String in catalog:
		if index<2 and Actor.is_zombie(id)!=(index==1):continue
		var title:String = catalog[id] if index<2 or index==5 else catalog[id][0]
		var kind:String = ["actor","actor","background","brush","prop","effect","audio"][index]
		if index==6:
			UI.button(content,"＋  "+title,4,offset+count*36,164,31,request.emit.bind(kind,id))
		else:
			var b := UI.button(content,"",4+(count%2)*85,offset+count/2*87,80,82,request.emit.bind(kind,id),0,title)
			b.clip_contents = true
			if index<2 or index==5:
				var actor = Actor.new() if index<2 else Film.Effects.new()
				b.add_child(actor)
				actor.setup(id)
				var bounds:Rect2 = actor.bounds()
				var factor := minf(66/maxf(bounds.size.x,1),58/maxf(bounds.size.y,1))
				actor.scale = Vector2.ONE*factor
				actor.position = Vector2(40,31)-bounds.get_center()*factor
			else:
				var icon := TextureRect.new()
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				icon.texture = Film.Ground.preview(id) if index==3 else catalog[id][1]
				UI.place(b,icon,4,4,72,53)
				if index==2 and id in ["pool","mist"]:
					var water := TextureRect.new()
					water.texture = Film.Ground.WATER if id=="pool" else Film.Ground.NIGHT_WATER
					water.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					water.mouse_filter = Control.MOUSE_FILTER_IGNORE
					UI.place(icon,water,13,25,37,9)
				if index==3:brushes[id] = b
			UI.label(b,title,0,58,80,21,12,UI.TEXT,true)
		count += 1
	if UI.mobile():
		for button:Control in content.get_children():
			button.mouse_filter = MOUSE_FILTER_PASS
	content.custom_minimum_size = Vector2(171,offset+(count*36 if index==6 else (count+1)/2*87))


func mark(brush:String) -> void:
	for id in brushes:
		UI.paint(brushes[id],2 if id==brush else 0)
