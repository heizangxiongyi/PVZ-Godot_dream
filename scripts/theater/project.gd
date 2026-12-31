extends RefCounted
## 所有时间以秒存储，编辑、预演与导出共享同一组变换。
const FPS := 24.0
const CURVES := {"smooth":"平滑进出", "linear":"匀速", "in":"先慢后快", "out":"先快后慢", "back":"回弹", "bounce":"多次弹跳", "hold":"保持 / 硬切"}
const CHANNELS := {"position":"位置","rotation":"旋转","scale":"缩放","alpha":"不透明度","flip":"翻转","action":"动作"}
const PARTS := {"position":["x","y"],"rotation":["r"],"scale":["sx","sy"],"alpha":["alpha"],"flip":["flip"],"action":["action"]}
const STEPS := ["flip","action"]
const CAMERA_CHANNELS:Array[String] = ["position","rotation","scale"]
const ART_CHANNELS:Array[String] = ["position","rotation","scale","alpha","flip"]
const ACTOR_CHANNELS:Array[String] = ["position","rotation","scale","alpha","flip","action"]
const FIELDS := ["x","y","sx","sy","r","alpha"]
const HERE := Vector2(640,360)
const SCENES := {
	"yard":["晴日庭院",preload("res://assets/image/background/background1.jpg")],
	"night":["月夜庭院",preload("res://assets/image/background/background2.jpg")],
	"pool":["泳池",preload("res://assets/image/background/background3.jpg")],
	"mist":["夜间泳池",preload("res://assets/image/background/background4.jpg")],
	"roof":["屋顶",preload("res://assets/image/background/background5.jpg")],
	"house":["温室",preload("res://assets/image/garden/Background_Greenhouse.jpg")],
	"mushroom":["蘑菇园",preload("res://assets/image/garden/Background_MushroomGarden.jpg")],
	"fish":["水族馆",preload("res://assets/image/garden/aquarium1.jpg")],
}
const PROPS := {
	"gift":["礼物",preload("res://assets/image/garden/Present.png")],
	"music":["留声机",preload("res://assets/image/garden/Phonograph.png")],
	"water":["洒水壶",preload("res://assets/image/garden/WateringCan.png")],
	"cart":["独轮车",preload("res://assets/image/garden/Zen_WheelBarrow.png")],
	"brain":["脑子",preload("res://assets/image/main_game_item/brain.png")],
	"pot":["花瓶",preload("res://assets/image/main_game_item/Scary_Pot.png")],
	"car":["车钥匙",preload("res://assets/image/main_game_item/CarKeys.png")],
	"choc":["巧克力",preload("res://assets/image/garden/chocolate.png")],
	"pot2":["花盆",preload("res://assets/reanim/Pot_water_base.png")],
	"spray":["喷雾",preload("res://assets/image/garden/bug_spray.png")],
}
const SOUNDS := {
	"groan":["僵尸低语",preload("res://assets/audio/SFX/zombie/groan/groan.ogg")],
	"throw":["发射",preload("res://assets/audio/SFX/plant/throw1.ogg")],
	"hit":["命中",preload("res://assets/audio/SFX/bullet/splat1.ogg")],
	"chime":["风铃",preload("res://assets/audio/SFX/item/chime.ogg")],
	"swing":["挥动",preload("res://assets/audio/SFX/item/swing.ogg")],
	"freeze":["结冰",preload("res://assets/audio/SFX/plant/frozen.ogg")],
}
const Effects := preload("res://scripts/theater/effects.gd")
const Ground := preload("res://scripts/plant_walk/garden_ground.gd")


static func frame(t:float) -> float:
	return roundf(t*FPS)/FPS


static func key(t:float,at:Vector2,scale_factor:=1.0,action:="idle",curve:="smooth",rotation:=0.0) -> Dictionary:
	return {"t":frame(t),"x":at.x,"y":at.y,"sx":scale_factor,"sy":scale_factor,"r":rotation,
		"alpha":1.0,"action":action,"curve":curve,"flip":false}


static func channels(item:Dictionary) -> Array[String]:
	match item.kind:
		"camera":return CAMERA_CHANNELS
		"actor":return ACTOR_CHANNELS
		"audio","subtitle":return []
	return ART_CHANNELS


static func property_of(field:String) -> String:
	if field=="scale":return "scale"
	for channel:String in PARTS:
		if field in PARTS[channel]:return channel
	return ""


static func layer(id:int,kind:String,title:String,asset:String,points:Array) -> Dictionary:
	var item := {"id":id,"kind":kind,"name":title,"asset":asset,"locked":false,"visible":true}
	if not points.is_empty():_split(item,points)
	return item


static func clip(id:int,kind:String,title:String,asset:String,t:float,length:float,words:="") -> Dictionary:
	var item := layer(id,kind,title,asset,[])
	item.merge({"start":frame(t),"length":length,"volume":1.0,"offset":0.0,"text":words,"font":41,"y":615})
	return item


static func effect(id:int,asset:String,pos:Vector2,start:float,end:float,amount:=1.0) -> Dictionary:
	# 动态表情的内部动作由素材控制，入场与淡出只使用不透明度。
	var item := layer(id,"effect",Effects.ITEMS[asset],asset,[key(0,pos,amount)])
	start = frame(start)
	end = frame(end)
	var track:Array = item.tracks.alpha
	if start>0:track.append({"t":0.0,"alpha":0.0,"curve":"hold"})
	track.append({"t":start,"alpha":1.0,"curve":"smooth"})
	if end-start>0.25:track.append({"t":frame(end-0.2),"alpha":1.0,"curve":"smooth"})
	if end>start:track.append({"t":end,"alpha":0.0,"curve":"smooth"})
	return item


static func blank() -> Dictionary:
	return {"format":"PlantStage2","duration":12.0,"tiles":{},"layers":[layer(1,"camera","摄影机","",[key(0,HERE)])]}


static func demo() -> Dictionary:
	var doc := blank()
	doc.duration = 10.0
	var cam: Dictionary = doc.layers[0]
	_split(cam,[key(0,HERE),key(2.1,Vector2(607,380),1.12),key(3.2,Vector2(580,385),1.21),
		key(4,Vector2(660,374),1.32),key(5.8,Vector2(660,374),1.32),key(6.6,Vector2(530,390),1.28),
		key(7.35,Vector2(530,390),1.28,"idle","out"),key(7.78,Vector2(709,382),1.74),key(10,Vector2(709,382),1.84)])
	var flower := layer(3,"actor","向日葵","sun",[key(0,Vector2(730,504),2.36),key(3.3,Vector2(730,504),2.36),
		key(3.75,Vector2(730,494),2.4,"idle","smooth",-6),key(4.2,Vector2(730,504),2.36),
		key(7.4,Vector2(730,504),2.36),key(7.75,Vector2(738,495),2.5,"idle","smooth",6),key(8.2,Vector2(735,504),2.36)])
	flower.base.flip = true
	doc.layers.append(layer(2,"actor","豌豆射手","pea",[key(0,Vector2(200,515),2.34),key(1.75,Vector2(430,515),2.34),
		key(5.8,Vector2(430,515),2.34),key(6.3,Vector2(471,513),2.46,"idle","smooth",6),
		key(7.25,Vector2(462,515),2.34)]))
	doc.layers.append(flower)
	doc.layers.append(layer(4,"actor","普通僵尸","zombie",[key(0,Vector2(1085,455),1.54),key(6,Vector2(1000,455),1.54),
		key(8,Vector2(960,455),1.54,"attack")]))
	doc.layers.append(clip(6,"subtitle","豌豆射手","",0.3,2.5,"豌豆射手：你昨天晚上去哪了？"))
	doc.layers.append(clip(7,"subtitle","向日葵","",3,2.65,"向日葵：我出去收集阳光了。"))
	doc.layers.append(clip(8,"subtitle","豌豆射手","",5.85,1.75,"豌豆射手：可昨天是晚上啊！"))
	doc.layers.append(clip(9,"audio","僵尸低语","groan",7.85,minf(2,SOUNDS.groan[1].get_length())))
	doc.layers.append(effect(10,"question",Vector2(453,268),5.85,7.4,0.97))
	doc.layers.append(effect(11,"sweat",Vector2(797,311),7.8,10.0,0.73))
	doc.layers.append(layer(5,"background","月夜庭院","night",[key(0,HERE)]))
	return doc


static func factor(curve:String,u:float) -> float:
	match curve:
		"smooth":return u*u*(3-2*u)
		"in":return u*u
		"out":return 1.0-(1-u)*(1-u)
		"back":return 1+2.70158*pow(u-1,3)+1.70158*pow(u-1,2)
		"bounce":
			if u<1/2.75:return 7.5625*u*u
			if u<2/2.75:return 7.5625*pow(u-1.5/2.75,2)+0.75
			if u<2.5/2.75:return 7.5625*pow(u-2.25/2.75,2)+0.9375
			return 7.5625*pow(u-2.625/2.75,2)+0.984375
		"hold":return 0.0
	return u


static func index_at(points:Array,t:float) -> int:
	for i in points.size():
		if absf(points[i].t-t)<0.0001:
			return i
	return -1


# base 是节点的静态变换。每个通道只保留自己的字段，位置、角度为相对位移，
# 缩放和透明度为倍率。更改节点的摆位不会重写任何已有关键帧。
static func _split(item:Dictionary,points:Array) -> void:
	var first:Dictionary = points[0]
	var base := {}
	for channel:String in PARTS:
		for field:String in PARTS[channel]:
			base[field] = first[field]
	item.base = base
	item.tracks = {}
	for channel in channels(item):
		item.tracks[channel] = []
		if not varies(points,channel):continue
		if channel=="alpha":base.alpha = 1.0
		var previous:Dictionary = {}
		for p:Dictionary in points:
			if channel in STEPS and previous.get(channel)==p[channel]:continue
			item.tracks[channel].append(relative_key(item,channel,p.t,p,p.curve))
			previous = p


static func varies(points:Array,channel:String) -> bool:
	for p:Dictionary in points:
		for field:String in PARTS[channel]:
			if points[0][field]!=p[field]:return true
	return false


static func upgrade(doc:Dictionary) -> void:
	if doc.format!="PlantStage1":return
	for item in doc.layers:
		for p in item["keys"]:
			p.sx = maxf(0.02,p.sx)
			p.sy = maxf(0.02,p.sy)
			p.alpha = clampf(p.alpha,0,1)
		if not item["keys"].is_empty():_split(item,item["keys"])
		item.erase("keys")
	doc.format = "PlantStage2"


static func _left(points:Array,t:float) -> int:
	var lo := 0
	var hi := points.size()
	while lo<hi:
		var mid := (lo+hi)/2
		if points[mid].t<=t+0.00001:lo = mid+1
		else:hi = mid
	return maxi(0,lo-1)


static func curve_at(item:Dictionary,channel:String,t:float) -> String:
	if channel in STEPS:return "hold"
	var track:Array = item.tracks[channel]
	if track.is_empty():return "smooth"
	return track[_left(track,t)].curve


static func sample(item:Dictionary,t:float) -> Dictionary:
	var result:Dictionary = item.base.duplicate()
	result.time = maxf(0,t)
	for channel in channels(item):
		var points:Array = item.tracks[channel]
		if points.is_empty():continue
		var i := _left(points,t)
		var a:Dictionary = points[i]
		if channel in STEPS:
			result[channel] = a[channel]
			if channel=="action":
				while i>0 and points[i-1].action==a.action:i -= 1
				result.time = maxf(0.0,t-points[i].t)
			continue
		var b:Dictionary = points[mini(i+1,points.size()-1)]
		var u := factor(a.curve,clampf((t-a.t)/(b.t-a.t),0,1)) if b.t>a.t else 0.0
		for field:String in PARTS[channel]:
			var value := lerpf(a[field],b[field],u)
			if channel=="scale" or channel=="alpha":result[field] *= value
			else:result[field] += value
	result.sx = maxf(0.02,result.sx)
	result.sy = maxf(0.02,result.sy)
	result.alpha = clampf(result.alpha,0,1)
	return result


static func relative_key(item:Dictionary,channel:String,t:float,pose:Dictionary,curve:String) -> Dictionary:
	var point := {"t":t,"curve":"hold" if channel in STEPS else curve}
	for field:String in PARTS[channel]:
		match channel:
			"scale","alpha":point[field] = float(pose[field])/maxf(item.base[field],0.00001)
			"position","rotation":point[field] = pose[field]-item.base[field]
			_:point[field] = pose[field]
	return point


static func insert(points:Array,point:Dictionary) -> void:
	var i := index_at(points,point.t)
	if i>=0:
		points[i] = point
	else:
		points.append(point)
		points.sort_custom(func(a,b):return a.t<b.t)


static func record(item:Dictionary,channel:String,t:float,pose:Dictionary,curve:="") -> void:
	if curve.is_empty():curve = curve_at(item,channel,t)
	if channel=="alpha" and item.base.alpha==0:item.base.alpha = 1.0
	insert(item.tracks[channel],relative_key(item,channel,frame(t),pose,curve))


static func clear_track(item:Dictionary,channel:String,t:float) -> void:
	var pose := sample(item,t)
	for field:String in PARTS[channel]:
		item.base[field] = pose[field]
	item.tracks[channel].clear()


static func in_clip(item:Dictionary,t:float) -> bool:
	return item.visible and t>=item.start and t<item.start+item.length
