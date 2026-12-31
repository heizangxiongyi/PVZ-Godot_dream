extends Node2D
## 所有镜头都在 1280 × 720 的独立视口内取景。舞台选框只在外层编辑器显示。
const Film := preload("res://scripts/theater/project.gd")
const Archive := preload("res://scripts/theater/archive.gd")
const Actor := preload("res://scripts/theater/actor.gd")
const Ground := Film.Ground
var doc:Dictionary
var archive:Archive
var world := Node2D.new()
var actors := {}
var boxes := {}
var sounds := {}
var floor_layer := Node2D.new()
var surface := Ground.new()
var camera_pose := Transform2D.IDENTITY


func _ready() -> void:
	var matte := ColorRect.new()
	matte.size = Vector2(1280,720)
	matte.z_index = -2
	matte.color = Color("#102126")
	add_child(matte)
	add_child(world)
	world.add_child(floor_layer)
	floor_layer.draw.connect(_draw_floor)
	# 仅取用工坊的静态地块绘制，保证任意时刻重新定位的画面一致。
	floor_layer.add_child(surface)
	surface.hide()


func _draw_floor() -> void:
	for cell:String in doc.tiles:
		surface._surface(floor_layer,Vector2i(int(cell)%16,int(cell)/16),doc.tiles[cell])


func rebuild(film:Dictionary,storage:Archive) -> void:
	doc = film
	archive = storage
	for node in actors.values():
		node.free()
	actors.clear()
	sounds.clear()
	boxes.clear()
	floor_layer.queue_redraw()
	for i in doc.layers.size():
		var item:Dictionary = doc.layers[i]
		var id:int = item.id
		match item.kind:
			"actor","effect":
				var actor = Actor.new() if item.kind=="actor" else Film.Effects.new()
				world.add_child(actor)
				actor.setup(item.asset)
				actors[id] = actor
				boxes[id] = actor.bounds()
			"prop","background":
				var is_bg:bool = item.kind=="background"
				var catalog := Film.SCENES if is_bg else Film.PROPS
				var tex:Texture2D = catalog[item.asset][1] if catalog.has(item.asset) else archive.media[item.asset]
				var art := Sprite2D.new()
				art.texture = tex
				var holder := Node2D.new()
				world.add_child(holder)
				holder.add_child(art)
				var dimensions := tex.get_size()
				var fit := maxf(1280/dimensions.x,720/dimensions.y) if is_bg else 150/maxf(dimensions.x,dimensions.y)
				art.scale = Vector2.ONE*fit
				# 原版院子只预留池位，水面是独立图层。
				if is_bg and item.asset in ["pool","mist"]:
					var pool := Sprite2D.new()
					art.add_child(pool)
					pool.position = Vector2(610,357)-dimensions/2
					pool.scale = Vector2(1.00531,1.02405)
					pool.texture = Ground.WATER if item.asset=="pool" else Ground.NIGHT_WATER
				actors[id] = holder
				boxes[id] = Rect2(-dimensions*fit/2,dimensions*fit)
			"subtitle":
				var label := Label.new()
				add_child(label)
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.add_theme_constant_override("outline_size",9)
				label.add_theme_color_override("font_outline_color",Color("#081219ed"))
				label.add_theme_color_override("font_color",Color("#fffce6"))
				label.position.x = 48
				label.size = Vector2(1184,1)
				label.z_index = 800-i
				actors[id] = label
				continue
			"audio":
				var player := AudioStreamPlayer.new()
				add_child(player)
				player.stream = archive.sound(item.asset)
				sounds[id] = player
				actors[id] = player
				continue
			_:continue
		actors[id].z_index = -1 if item.kind=="background" else 300-i


func seek(t:float) -> void:
	var pose := Film.sample(doc.layers[0],t)
	camera_pose = Transform2D(-deg_to_rad(pose.r),Vector2.ZERO).scaled(Vector2.ONE*pose.sx)
	camera_pose.origin = Film.HERE-camera_pose.basis_xform(Vector2(pose.x,pose.y))
	world.transform = camera_pose
	var caption_bottom := 705.0
	for item in doc.layers:
		if item.kind=="camera" or item.kind=="audio":
			continue
		var obj:Node = actors[item.id]
		if item.kind=="subtitle":
			var label := obj as Label
			label.visible = Film.in_clip(item,t)
			if label.visible:
				if label.text!=item.text or label.get_theme_font_size("font_size")!=int(item.font):
					label.text = item.text
					label.add_theme_font_size_override("font_size",int(item.font))
					label.size = Vector2(1184,1)
				label.position.y = maxf(0,minf(item.y,caption_bottom-label.size.y))
				caption_bottom = label.position.y-5
			continue
		var sprite := obj as Node2D
		sprite.visible = item.visible
		if not item.visible:
			continue
		var p := Film.sample(item,t)
		sprite.transform = Transform2D(deg_to_rad(p.r),Vector2(-p.sx if p.flip else p.sx,p.sy),0,Vector2(p.x,p.y))
		sprite.modulate.a = p.alpha
		if item.kind in ["actor","effect"]:
			sprite.pose(p.action,p.time)
	get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE


func pick(point:Vector2) -> int:
	for item in doc.layers:
		if item.kind in ["actor","prop","effect"] and not item.locked and item.visible and actors[item.id].modulate.a>0.001:
			var local:Vector2 = actors[item.id].global_transform.affine_inverse()*point
			if boxes[item.id].has_point(local):
				return item.id
	return 0


func corners(id:int) -> PackedVector2Array:
	if not boxes.has(id) or not actors[id].visible:
		return []
	var area:Rect2 = boxes[id]
	var shape := PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
	return actors[id].global_transform * shape


func mute() -> void:
	for audio in sounds.values():
		audio.stop()


func sync_audio(t:float) -> void:
	for item in doc.layers:
		if item.kind!="audio":continue
		var audio:AudioStreamPlayer = sounds[item.id]
		var offset:float = item.offset+t-item.start
		if not Film.in_clip(item,t) or offset>=audio.stream.get_length() or item.volume==0:
			if audio.playing:audio.stop()
		elif not audio.playing or absf(audio.get_playback_position()-offset)>0.25:
			audio.volume_db = linear_to_db(item.volume)
			audio.play(offset)


func audio_clips() -> Array:
	var result := []
	for item in doc.layers:
		if item.kind=="audio" and item.visible and item.volume>0 and item.start<doc.duration:
			result.append({"path":archive.audio_path(item.asset),"start":item.start,"length":item.length,
				"offset":item.offset,"volume":item.volume})
	return result
