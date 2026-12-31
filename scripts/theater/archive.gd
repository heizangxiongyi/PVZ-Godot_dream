extends RefCounted
## 便携工程。只解析 JSON 和嵌入的媒体字节，不加载外部路径或执行脚本。
const Film := preload("res://scripts/theater/project.gd")
const Actor := preload("res://scripts/theater/actor.gd")
const LEGACY := "PlantStage1"
const CURRENT := "PlantStage2"
const LIMIT := 128 * 1024 * 1024
const MAX_FILE := 32 * 1024 * 1024
const MAGIC := "PSTG01"
const PICTURES := ["jpg","jpeg","png","webp"]
const AUDIO := ["mp3","wav","ogg"]
var error := ""
var blobs := {}
var media := {}


func _decode(data:PackedByteArray,ext:String) -> Resource:
	if ext in PICTURES:
		var img := Image.new()
		var status := ERR_INVALID_DATA
		match ext:
			"jpg","jpeg":status = img.load_jpg_from_buffer(data)
			"png":status = img.load_png_from_buffer(data)
			"webp":status = img.load_webp_from_buffer(data)
		if status==OK and img.get_width()<=8192 and img.get_height()<=8192:
			return ImageTexture.create_from_image(img)
	elif ext=="mp3":
		return AudioStreamMP3.load_from_buffer(data)
	elif ext=="ogg":
		return AudioStreamOggVorbis.load_from_buffer(data)
	elif ext=="wav":
		return AudioStreamWAV.load_from_buffer(data)
	return null


func add_media(path:String,ext:="") -> String:
	error = "文件无法读取或超过 32 MB"
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>MAX_FILE:
		return ""
	if ext.is_empty():ext = path.get_extension().to_lower()
	var data := file.get_buffer(file.get_length())
	var id := _identifier(data,ext)
	if not media.has(id):
		var decoded := _decode(data,ext)
		if decoded==null:
			error = "无法解码。支持 PNG、JPG、WebP、WAV、OGG、MP3。"
			return ""
		media[id] = decoded
		blobs[id] = data
	error = ""
	return id


static func _identifier(data:PackedByteArray,ext:String) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish().hex_encode()+"."+ext


func sound(id:String) -> AudioStream:
	return Film.SOUNDS[id][1] if Film.SOUNDS.has(id) else media.get(id)


func audio_path(id:String) -> String:
	if Film.SOUNDS.has(id):
		return sound(id).resource_path
	var path := "user://theater_audio/"+id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file or not file.store_buffer(blobs[id]):
		return ""
	file.close()
	return ProjectSettings.globalize_path(path)


func save(path:String,doc:Dictionary) -> bool:
	# 老工程另存时不改动正在编辑的文档，写出的清单统一使用新版轨道。
	if doc.get("format") is String and doc.format==LEGACY:
		doc = doc.duplicate(true)
	if not _prepare(doc,Actor.ITEMS,media):
		error = "工程数据不完整，请检查图层、关键帧和素材"
		return false
	error = "写入工程失败，请检查目录权限或磁盘空间"
	var assets := {}
	var total := 0
	for item in doc.layers:
		if blobs.has(item.asset) and not assets.has(item.asset):
			assets[item.asset] = blobs[item.asset]
			total += blobs[item.asset].size()
	if total>LIMIT:
		error = "工程媒体合计超过 128 MB，请缩小图片或音频"
		return false
	var manifest := JSON.stringify(doc,"",false,true).to_utf8_buffer()
	if manifest.size()>8388608:
		error = "工程过大"
		return false
	var tmp := path+".tmp-"+str(Time.get_ticks_usec())
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(MAGIC.to_ascii_buffer())
	file.store_32(manifest.size())
	file.store_buffer(manifest)
	file.store_32(assets.size())
	for id:String in assets:
		file.store_pascal_string(id)
		file.store_32(assets[id].size())
		file.store_buffer(assets[id])
	file.flush()
	var ok := file.get_error()==OK and file.get_length()==file.get_position()
	file.close()
	if not ok or DirAccess.rename_absolute(tmp,path)!=OK:
		DirAccess.remove_absolute(tmp)
		return false
	error = ""
	return true


func _bytes(file:FileAccess,limit:int) -> PackedByteArray:
	if file.get_length()-file.get_position()<4:
		return PackedByteArray()
	var size := file.get_32()
	if size<1 or size>limit or size>file.get_length()-file.get_position():
		return PackedByteArray()
	return file.get_buffer(size)


func read(path:String,actors:Dictionary) -> Dictionary:
	error = "工程损坏、版本不匹配或素材无法识别"
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()>LIMIT+10000000 or file.get_length()<15:
		return {}
	if file.get_buffer(6).get_string_from_ascii()!=MAGIC:
		return {}
	var json := JSON.new()
	if json.parse(_bytes(file,8388608).get_string_from_utf8())!=OK:
		return {}
	var doc:Variant = json.data
	if not doc is Dictionary or doc.get("format") not in [LEGACY,CURRENT]:
		return {}
	if file.get_length()-file.get_position()<4:
		return {}
	var count := file.get_32()
	if count>200:
		return {}
	# 只有整个文件和所有素材都校验通过才替换原工程的资源。
	var incoming := {}
	var decoded := {}
	var remaining := LIMIT
	for i in count:
		var id := _bytes(file,90).get_string_from_utf8()
		var data := _bytes(file,mini(MAX_FILE,remaining))
		var ext := id.get_extension()
		if data.is_empty() or incoming.has(id) or (ext not in AUDIO and ext not in PICTURES):
			return {}
		if id!=_identifier(data,ext):
			return {}
		var resource := _decode(data,ext)
		if not resource:
			return {}
		remaining -= data.size()
		incoming[id] = data
		decoded[id] = resource
	if file.get_position()!=file.get_length() or not _prepare(doc,actors,decoded):
		return {}
	blobs = incoming
	media = decoded
	error = ""
	return doc


func _prepare(doc:Dictionary,actors:Dictionary,resources:Dictionary) -> bool:
	if not _validate(doc,actors,resources):
		return false
	if doc.format==LEGACY:
		# 字幕、配音在没有动画时也可能省略空的 keys。
		for item in doc.layers:
			if not item.has("keys"):
				item["keys"] = []
		Film.upgrade(doc)
		return doc.format==CURRENT and _validate(doc,actors,resources)
	return true


func _num(v:Variant,low:float,high:float) -> bool:
	return (v is float or v is int) and is_finite(v) and v>=low and v<=high


func _valid_parts(values:Dictionary,parts:Array,base:bool=false) -> bool:
	for field in parts:
		var v:Variant = values.get(field)
		match field:
			"x","y","r":
				var bound := 100000 if base else 200000
				if not _num(v,-bound,bound):return false
			"sx","sy":
				# 旧工程从 0.02 放大到 100000，转换为相对值可达五百万倍。
				if not _num(v,0,100000 if base else 5000000) or v<=0:return false
			"alpha":
				if not _num(v,0,1 if base else 100000):return false
			"action":
				if v not in ["idle","attack"]:return false
			"flip":
				if not v is bool:return false
			_:return false
	return true


func _valid_points(points:Variant,parts:Array,legacy:bool=false) -> bool:
	if not points is Array or (legacy and points.is_empty()):
		return false
	var last := -1.0
	for k in points:
		if not k is Dictionary or not _num(k.get("t"),0,300) or k.t<=last:
			return false
		if not k.get("curve") is String or not Film.CURVES.has(k.curve):
			return false
		if legacy:
			# 老版所有属性共用一组关键帧，升级之前仍按旧版取值范围读取。
			if k.get("action") not in ["idle","attack"] or not k.get("flip") is bool:
				return false
			for field in ["x","y","r","sx","sy","alpha"]:
				if not _num(k.get(field),-100000,100000):return false
		elif not _valid_parts(k,parts):
			return false
		last = k.t
	return true


func _valid_tracks(item:Dictionary) -> bool:
	if item.has("keys") or not item.get("base") is Dictionary or not item.get("tracks") is Dictionary:
		return false
	# 即使某一图层没有动作轨，基础姿态也应包含全部属性。
	for parts in Film.PARTS.values():
		if not _valid_parts(item.base,parts,true):
			return false
	var channels := Film.channels(item)
	if item.tracks.size()!=channels.size():
		return false
	for channel in channels:
		if not _valid_points(item.tracks.get(channel),Film.PARTS[channel]):
			return false
	return true


func _valid_clip(item:Dictionary,resources:Dictionary) -> bool:
	if item.has("base") or item.has("tracks"):
		return false
	if item.has("keys") and (not item["keys"] is Array or not item["keys"].is_empty()):
		return false
	if not _num(item.get("start"),0,300) or not _num(item.get("length"),0.001,36000):
		return false
	if item.kind=="audio":
		if not Film.SOUNDS.has(item.asset) and not resources.get(item.asset) is AudioStream:
			return false
		return _num(item.get("volume"),0,2) and _num(item.get("offset"),0,36000)
	return item.get("text") is String and _num(item.get("font"),10,160) and _num(item.get("y"),0,720)


func _validate(doc:Dictionary,actors:Dictionary,resources:Dictionary=media) -> bool:
	if doc.get("format") not in [LEGACY,CURRENT]:
		return false
	if not _num(doc.get("duration"),1,300) or not doc.get("layers") is Array or not doc.get("tiles") is Dictionary:
		return false
	if doc.layers.size()>200 or doc.layers.is_empty() or doc.tiles.size()>144:
		return false
	for cell in doc.tiles:
		if not cell is String or not cell.is_valid_int() or int(cell)<0 or int(cell)>=144:
			return false
		if not doc.tiles[cell] is String or not Film.Ground.TYPES.has(doc.tiles[cell]):
			return false
	var ids := {}
	for item in doc.layers:
		if not item is Dictionary or not _num(item.get("id"),1,10000000) or item.id!=int(item.id):
			return false
		if not item.get("name") is String or not item.get("asset") is String or not item.get("visible") is bool or not item.get("locked") is bool:
			return false
		item.id = int(item.id)
		if ids.has(item.id):
			return false
		ids[item.id] = true
		var id:String = item.asset
		match item.get("kind"):
			"camera":
				if item.id!=1 or item.locked or not item.visible:return false
			"effect":
				if not Film.Effects.ITEMS.has(id):return false
			"actor":
				if not actors.has(id):return false
			"prop":
				if not Film.PROPS.has(id) and not resources.get(id) is Texture2D:return false
			"background":
				if not Film.SCENES.has(id) and not resources.get(id) is Texture2D:return false
			"subtitle","audio":
				if not _valid_clip(item,resources):return false
				continue
			_:return false
		if item.has("start"):return false
		if doc.format==LEGACY:
			if not _valid_points(item.get("keys"),[],true):return false
		elif not _valid_tracks(item):
			return false
	return doc.layers[0].kind=="camera"
