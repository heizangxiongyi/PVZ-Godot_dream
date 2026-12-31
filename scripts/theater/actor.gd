extends Node2D
## 剧场只采样原角色的外观，战斗节点不进入场景树，不启动 AI、计时器或音效。
const ITEMS := {
	"pea": "豌豆射手",
	"sun": "向日葵",
	"cherry": "樱桃炸弹",
	"nut": "坚果",
	"ice": "冰豌豆",
	"chomper": "大嘴花",
	"repeater": "双发射手",
	"puff": "小喷菇",
	"fume": "大喷菇",
	"squash": "倭瓜",
	"pepper": "火爆辣椒",
	"cactus": "仙人掌",
	"blover": "三叶草",
	"star": "杨桃",
	"cabbage": "卷心菜投手",
	"corn": "玉米投手",
	"leaf": "叶子保护伞",
	"melon": "西瓜投手",
	"gatling": "机枪射手",
	"twin": "双子向日葵",
	"gloom": "忧郁菇",
	"cat": "猫尾草",
	"winter": "冰西瓜",
	"fire": "火豌豆",
	"zombie": "普通僵尸",
	"flag": "旗帜僵尸",
	"cone": "路障僵尸",
	"pole": "撑杆僵尸",
	"bucket": "铁桶僵尸",
	"paper": "读报僵尸",
	"door": "铁门僵尸",
	"football": "橄榄球僵尸",
	"ladder": "梯子僵尸",
	"yeti": "雪人僵尸",
	"giant": "巨人僵尸",
	"imp": "小鬼僵尸",
}

# 资源路径、待机、攻击、独立的头部待机轨（可选）。演员名单同时限定可加载的资源。
const CLIPS := {
	"pea": ["plant/plant_001_pea_shooter_single.tscn", "Idle", "Head_Attack", "Head_Idle"],
	"sun": ["plant/plant_002_sun_flower.tscn", "SunFlower_idle", ""],
	"cherry": ["plant/plant_003_cherry_bomb.tscn", "CherryBomb_idle", "CherryBomb_explode"],
	"nut": ["plant/plant_004_wall_nut.tscn", "Wallnut_idle", "Wallnut_face"],
	"ice": ["plant/plant_006_snow_pea.tscn", "SnowPea_idle", "SnowPea_shooting", "SnowPea_head_idle"],
	"chomper": ["plant/plant_007_chomper.tscn", "Chomper_idle", "Chomper_bite"],
	"repeater": ["plant/plant_008_pea_shooter_double.tscn", "PeaShooter_idle", "PeaShooter_shooting", "PeaShooter_head_idle"],
	"puff": ["plant/plant_009_puff.tscn", "PuffShroom_idle", "PuffShroom_shooting"],
	"fume": ["plant/plant_011_fume_shroom.tscn", "FumeShroom_idle", "FumeShroom_shooting"],
	"squash": ["plant/plant_018_squash.tscn", "Squash_idle", "Squash_jumpdown"],
	"pepper": ["plant/plant_021_jalapeno.tscn", "Jalapeno_idle", "Jalapeno_explode"],
	"cactus": ["plant/plant_027_cactus.tscn", "Cactus_idle", "Cactus_shooting"],
	"blover": ["plant/plant_028_blover.tscn", "Blover_idle", "Blover_blow"],
	"star": ["plant/plant_030_star_fruit.tscn", "StarFruit_idle", "StarFruit_shoot"],
	"cabbage": ["plant/plant_033_cabbage_pult.tscn", "Cabbagepult_idle", "Cabbagepult_shooting"],
	"corn": ["plant/plant_035_corn_pult.tscn", "Cornpult_idle", "Cornpult_shooting"],
	"leaf": ["plant/plant_038_umbrella_leaf.tscn", "Umbrellaleaf_idle", "Umbrellaleaf_block"],
	"melon": ["plant/plant_040_melon_pult.tscn", "MelonPult_idle", "MelonPult_shooting"],
	"gatling": ["plant/plant_041_gatling_pea.tscn", "GatlingPea_idle", "GatlingPea_shooting", "GatlingPea_head_idle"],
	"twin": ["plant/plant_042_twin_sun_flower.tscn", "TwinSunFlower_idle", ""],
	"gloom": ["plant/plant_043_gloom_shroom.tscn", "GloomShroom_idle", "GloomShroom_shooting"],
	"cat": ["plant/plant_044_cattail.tscn", "Cattail_idle", "Cattail_shooting"],
	"winter": ["plant/plant_045_winter_melon.tscn", "WinterMelon_idle", "WinterMelon_shooting"],
	"fire": ["plant/plant_059_fire_pea.tscn", "Idle", "Head_Attack", "Head_Idle"],
	"zombie": ["zombie/zombie_001_norm.tscn", "Zombie_idle", "Zombie_eat"],
	"flag": ["zombie/zombie_002_flag.tscn", "Zombie_idle", "Zombie_eat"],
	"cone": ["zombie/zombie_003_cone.tscn", "Zombie_idle", "Zombie_eat"],
	"pole": ["zombie/zombie_004_pole_vaulter.tscn", "Zombie_polevaulter_idle", "Zombie_polevaulter_eat"],
	"bucket": ["zombie/zombie_005_bucket.tscn", "Zombie_idle", "Zombie_eat"],
	"paper": ["zombie/zombie_006_paper.tscn", "Zombie_paper_idle", "Zombie_paper_eat"],
	"door": ["zombie/zombie_007_screendoor.tscn", "Zombie_idle", "Zombie_eat"],
	"football": ["zombie/zombie_008_football.tscn", "Zombie_football_idle", "Zombie_football_eat"],
	"ladder": ["zombie/zombie_022_ladder.tscn", "Zombie_ladder_idle", "Zombie_ladder_laddereat"],
	"yeti": ["zombie/zombie_020_yeti.tscn", "Zombie_yeti_idle", "Zombie_yeti_eat"],
	"giant": ["zombie/zombie_024_gargantuar.tscn", "Zombie_gargantuar_idle", "Zombie_gargantuar_smash"],
	"imp": ["zombie/zombie_025_imp.tscn", "Zombie_imp_walk", "Zombie_imp_eat"],
}


static func is_zombie(id: String) -> bool:
	return CLIPS.has(id) and CLIPS[id][0].begins_with("zombie/")


static func scene_path(id: String) -> String:
	return "res://scenes/character/" + CLIPS[id][0] if CLIPS.has(id) else ""


# 只绑定可见节点上的属性轨，忽略原动画的发射、爆炸、伤害判定和音频回调。
class Clip:
	var animation: Animation
	var tracks: Array[int] = []
	var sprites: Array[Node2D] = []
	var properties: Array[StringName] = []

	func _init(source: Animation, host: Node2D, initial: Dictionary) -> void:
		animation = source
		for i in animation.get_track_count():
			if animation.track_get_type(i) != Animation.TYPE_VALUE or not animation.track_is_enabled(i):
				continue
			var path := animation.track_get_path(i)
			if path.get_name(0) != &"Body" or path.get_subname_count() != 1:
				continue
			var item := host.get_node_or_null(NodePath(path.get_concatenated_names())) as Node2D
			var property := path.get_subname(0)
			if item == null or property not in [&"position", &"scale", &"skew", &"rotation", &"visible",
					&"texture", &"self_modulate", &"modulate", &"offset", &"frame"]:
				continue
			if not initial.has(path):
				initial[path] = [item, property, item.get(property)]
			tracks.append(i)
			sprites.append(item)
			properties.append(property)

	func sample(time: float) -> void:
		var t := fposmod(time, animation.length)
		for j in tracks.size():
			sprites[j].set(properties[j], animation.value_track_interpolate(tracks[j], t))


var _idle: Clip
var _head: Clip
var _attack: Clip
var _initial := {}
var _animated: Array[AnimatedSprite2D] = []
var _body: Node2D
var _figure: Node2D
var _rate := 1.0
var _action := ""
var _time := -1.0
var _bounds := Rect2(-40, -80, 80, 80)


func setup(id: String) -> void:
	if not CLIPS.has(id):
		return
	if is_instance_valid(_figure):
		_figure.free()
	_head = null
	_attack = null
	_animated.clear()
	_initial.clear()
	_action = ""
	_time = -1.0
	var source := (load(scene_path(id)) as PackedScene).instantiate()
	var player := source.get_node("AnimationPlayer") as AnimationPlayer
	var tree := source.get_node("AnimationTree") as AnimationTree
	_rate = tree.get("parameters/TimeScale/scale")
	_figure = Node2D.new()
	add_child(_figure)
	_copy_visuals(source.get_node("Shadow"), _figure)
	_body = _copy_visuals(source.get_node("Body"), _figure)
	var clips: Array = CLIPS[id]
	_idle = Clip.new(player.get_animation(clips[1]), _figure, _initial)
	if not clips[2].is_empty():
		_attack = Clip.new(player.get_animation(clips[2]), _figure, _initial)
	if clips.size() == 4:
		_head = Clip.new(player.get_animation(clips[3]), _figure, _initial)
	source.free()
	pose("idle", 0.0)
	_bounds = _visual_bounds(_body, Transform2D.IDENTITY)
	if _bounds.has_area():
		_figure.position = Vector2(0, -_bounds.end.y + 3)
		_bounds.position += _figure.position
		_bounds = _bounds.grow(4)


func bounds() -> Rect2:
	return _bounds


func pose(action: String, time: float) -> void:
	if _idle == null or (_time == time and _action == action):
		return
	# 不同片段覆盖的轨道不同。从任意一帧回拖时都能还原未被覆盖的属性。
	if _action != action:
		for binding: Array in _initial.values():
			binding[0].set(binding[1], binding[2])
		_body.transform = Transform2D.IDENTITY
	_action = action
	_time = time
	var t := maxf(time, 0.0) * _rate
	_idle.sample(t)
	if action == "attack":
		if _attack:
			_attack.sample(t)
		else:
			# 向日葵没有射击片段，借用待机并加一个短促的前倾动作。
			var weight: float = pow(maxf(0.0, sin(t*TAU)), 3)
			_body.rotation = 0.19 * weight
			_body.scale = Vector2(1.0 + weight * 0.08, 1.0 - weight * 0.12)
	elif _head:
		_head.sample(t)
	for sprite in _animated:
		var frames := sprite.sprite_frames
		var speed := frames.get_animation_speed(sprite.animation)
		sprite.frame = floori(t * speed) % frames.get_frame_count(sprite.animation)


# 只复制美术节点；原有脚本、连接、碰撞、粒子与时间驱动状态均不能影响预演。
func _copy_visuals(source: Node2D, parent: Node2D) -> Node2D:
	var item: Node2D
	if source is Sprite2D:
		var still := Sprite2D.new()
		still.texture = source.texture
		still.centered = source.centered
		still.offset = source.offset
		still.flip_h = source.flip_h
		still.flip_v = source.flip_v
		still.region_enabled = source.region_enabled
		still.region_rect = source.region_rect
		item = still
	elif source is AnimatedSprite2D:
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = source.sprite_frames
		anim.animation = source.animation
		anim.centered = source.centered
		anim.offset = source.offset
		_animated.append(anim)
		item = anim
	else:
		item = Node2D.new()
	item.name = source.name
	item.transform = source.transform
	item.visible = source.visible
	item.modulate = source.modulate
	item.self_modulate = source.self_modulate
	item.show_behind_parent = source.show_behind_parent
	parent.add_child(item)
	for part in source.get_children():
		if part is Node2D and not (part is CollisionObject2D) and part.name != &"NodeDrop":
			_copy_visuals(part, item)
	return item


func _visual_bounds(item: Node2D, base: Transform2D) -> Rect2:
	if not item.visible:
		return Rect2()
	var xf := base * item.transform
	var box := Rect2()
	if item is Sprite2D and item.texture != null and item.self_modulate.a > 0.01:
		box = xf * item.get_rect()
	for part in item.get_children():
		var rect := _visual_bounds(part, xf)
		if rect.has_area():
			box = box.merge(rect) if box.has_area() else rect
	return box
