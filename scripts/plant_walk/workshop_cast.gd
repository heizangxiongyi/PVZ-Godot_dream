extends "res://scripts/plant_walk/lawn_walk.gd"
## 工坊直接使用探路场景的十个盆栽、手动攻击、瞄准和发射回调。
## 地形和走步是否合法由工坊判定，后台角色和当前出战角色共用一个位置。
const DEFAULT := ["pea","ice","fire","melon"]
# 顺序与头像图集一致。ID 同时用于本地编队和射击方式。
const CARDS := {
	"pea":["豌豆射手","001_pea_shooter_single","直线连射","#a7ea62"],
	"ice":["冰豌豆","006_snow_pea","十字结冰 3 秒","#83ecff"],
	"fire":["火豌豆","059_fire_pea","点燃灌木","#ff9654"],
	"melon":["西瓜投手","040_melon_pult","本行抛射","#b5e75d"],
	"cat":["猫尾草","044_cattail","瞄准飞刺","#fba0ce"],
	"lotus":["藕花仙子","067_lotus_fairy","本行抛射","#92e7ff"],
	"fume":["大喷菇","011_fume_shroom","平射 350","#d5a4fa"],
	"coconut":["椰子大炮","069_coconut_cannon","本行炮击","#fdc17f"],
	"cob":["玉米加农炮","048_cob_cannon","远程轰炸","#ffde68"],
	"cherry":["樱桃炸弹","003_cherry_bomb","右键引爆","#ff8787"],
	"leaf":["叶子保护伞","038_umbrella_leaf","被动防御","#a0ea8e"],
	"torch":["火炬树桩","023_torch_wood","被动强化","#ffc75c"],
}


const EXTRA := {
	"ice":preload("res://scenes/bullet/bullet_002_pea_snow.tscn"),
	"fire":preload("res://scenes/bullet/bullet_006_pea_fire.tscn"),
}
const LOCAL := ["torch","leaf","cherry"]
var active := ""
var actors := {}
var mounts := {}
var anchor: Node2D
var held_aim := false
var pointer_position := Vector2.ZERO
var enabled := false
var initial_children: Array[Node]


func _enter_tree() -> void:
	$FlowerPot/Camera2D.enabled = false
	$CherryPot.debug_show_both_bars = false
	$Interface.hide()
	$Terrain.hide()
	$Terrain.position = Vector2.ZERO


func _ready() -> void:
	super._ready()
	# 工坊统一路由输入，避免同一事件被两层处理。
	set_process_input(false)
	set_process_unhandled_input(false)
	set_process(false)
	mounts = {"pea":player,"cat":water_basin,"melon":melon_pot,"torch":torch_pot,
		"leaf":umbrella_pot,"cherry":cherry_pot,"lotus":lotus_pot,"coconut":cannon,
		"fume":fume_pot,"cob":cob,"ice":$IcePot,"fire":$FirePot}
	actors = {"pea":pea_shooter,"cat":cattail,"melon":melon_pult,"torch":torch_wood,
		"leaf":umbrella_leaf,"cherry":cherry_pot.active_plant,"lotus":lotus,"coconut":cannon,
		"fume":fume,"cob":cob,"ice":$IcePot/Ice,"fire":$FirePot/Fire}
	cherry_pot.plant_changed.connect(func(plant: Plant000Base): actors.cherry = plant)
	for id: String in EXTRA:
		pots.append(mounts[id])
		plants.append(actors[id])
		var attack: AttackComponentBulletBase = actors[id].attack_component
		attack.manual_shot_handler = _launch_element.bind(id)
		var tree := attack.animation_tree
		var speed: float = tree.get("parameters/TimeScale 2/scale")
		tree.set("parameters/TimeScale 2/scale",speed*ATTACK_SPEED_MULTIPLIER)
	initial_children = get_children()


# 工坊已有地形、关卡目标、网格和镜头，沿用探路的角色层。
func _plant_grass(_cell: Vector2i) -> void:
	pass


func _spawn_target(_scene: PackedScene, _columns: int, _row: int = START_CELL.y) -> void:
	pass


func _refresh_camera_view() -> void:
	pass


func _update_plant_order() -> void:
	pass


func _update_selection_frame() -> void:
	# 探路的朝向按选中格中心计算。编队栏已标出角色，这里保留鼠标计算基准。
	if selected_actor != null:
		selection_frame.position = selected_actor.position - _cell_foot_position(Vector2i.ZERO,selected_actor)


func _select_plant_at(point: Vector2) -> void:
	# 点中自己只选中，不触发连发。后台三位不能截获点击。
	if not _hits_actor(selected_actor,point):
		_begin_attack_hold(point)


func select(id: String) -> void:
	_stop_attack_hold()
	active = id
	selected_actor = mounts[id]
	for key: String in mounts:
		mounts[key].visible = key == id
	# 隐藏的火炬不能把同位置出膛的普通豌豆升级。
	torch_wood.get_node("Area2DUpBullet").monitoring = id == "torch"
	sync_position()
	if touch_pad:
		_touch_actor_changed()
	else:
		_face_selection_towards(pointer_position)
	_update_aim_preview()


func sync_position() -> void:
	if selected_actor == null:
		return
	for actor in pots:
		actor.position = anchor.position
	water_basin.position.y -= FLOWER_POT_VERTICAL_OFFSET
	selected_actor.z_index = anchor.z_index
	umbrella_leaf.lane = _plant_row(umbrella_pot)
	cherry_pot.row = _plant_row(cherry_pot)
	_update_selection_frame()


func _move_actor(new_position: Vector2, actor: Node2D) -> void:
	# 换人时沿用正在运行的探路 Tween，保留途中进度和水盆的脚底偏移。
	anchor.position = new_position
	if actor == water_basin:
		anchor.position.y += FLOWER_POT_VERTICAL_OFFSET
	sync_position()


func walk_to(cell: Vector2i) -> Tween:
	return _step_to(selected_actor,cell)


func _launch_element(id: String) -> void:
	var plant: Plant000Base = actors[id]
	var attack: AttackComponentBulletBase = plant.get_node("AttackComponent")
	var bullet := EXTRA[id].instantiate() as BulletLinear000Base
	bullet.init_bullet({
		Bullet000Base.E_InitParasAttr.BulletLane: floori(mounts[id].position.y / TILE_SIZE.y),
		Bullet000Base.E_InitParasAttr.Position: to_local(attack.markers_2d_bullet[0].global_position),
		Bullet000Base.E_InitParasAttr.Direction: Vector2(signf(plant.body.transform.determinant()),0),
	})
	bullet.damage_source = Global.make_plant_damage_source(plant.plant_type)
	bullet.speed = PROJECTILE_SPEED * ATTACK_SPEED_MULTIPLIER
	add_child(bullet)
	attack.play_throw_sfx()


func _draw_aim_preview() -> void:
	if active in EXTRA:
		var plant: Plant000Base = actors[active]
		var attack: AttackComponentBulletBase = plant.get_node("AttackComponent")
		var origin := to_local(attack.markers_2d_bullet[0].global_position)
		var side := signf(plant.body.transform.determinant())
		_draw_linear_preview(origin,Vector2(side,0),1.0/get_canvas_transform().get_scale().x)
	else:
		super._draw_aim_preview()


func _update_aim_preview() -> void:
	aim_preview.visible = enabled and _aim_button_down() and active not in LOCAL and get_viewport_rect().has_point(_cursor_position())
	if aim_preview.visible:
		aim_preview.queue_redraw()


func stop_input() -> void:
	if touch_pad:
		touch_pad.cancel()
	_stop_attack_hold()
	held_aim = false
	aim_preview.hide()


func pointer(event: InputEventMouseButton) -> void:
	pointer_position = event.position
	_face_selection_towards(pointer_position)
	if event.button_index == MOUSE_BUTTON_RIGHT:
		held_aim = true
	# 原输入分支区分左键、右键引爆和右键按住时的左键精瞄。
	if held_aim and event.button_index == MOUSE_BUTTON_LEFT and not (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
		event = event.duplicate()
		event.button_mask |= MOUSE_BUTTON_MASK_RIGHT
	super._unhandled_input(event)


func _cursor_position() -> Vector2:
	return super._cursor_position() if touch_pad else pointer_position


func _aim_button_down() -> bool:
	return super._aim_button_down() if touch_pad else held_aim


func _update_grid_guides() -> void:
	# 工坊在自己的绘制层上显示网格。
	pass


func advance(delta: float, dragging: bool) -> void:
	is_camera_dragging = dragging
	selected_actor.z_index = anchor.z_index
	_update_actor_controls(delta)


func fire(target: Vector2, free_aim := false) -> bool:
	# 供自动走图调用，同样经过探路的攻击请求与动画出手帧。
	if not enabled or active in LOCAL:
		return false
	pointer_position = get_global_transform_with_canvas()*target
	_try_manual_attack(pointer_position,free_aim)
	return true


func cooldown(id: String) -> float:
	if id == "cherry" and cherry_pot.primed:
		return cherry_pot.REGROW_SECONDS-cherry_pot.elapsed
	if id == "cob" and not cob.is_bullet:
		return maxf(0.1,cob.charge_cd_timer.time_left)
	if id == "coconut":
		return cannon_anim.rest_left
	return 0.0


func clear_projectiles() -> void:
	stop_input()
	# 尚未走到发射帧的射击一并取消，避免撤回后再次点燃灌木。
	for id: String in ["pea","ice","fire","melon","cat","fume"]:
		var attack: AttackComponentBulletBase = actors[id].attack_component
		var tree := attack.animation_tree
		if tree.get(ATTACK_ACTIVE) or tree.get(attack.attack_para) != AnimationNodeOneShot.ONE_SHOT_REQUEST_NONE:
			tree.set(attack.attack_para,AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	for node in get_children():
		if node not in initial_children:
			node.free()
