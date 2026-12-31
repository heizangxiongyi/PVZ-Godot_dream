extends Node2D

const WalkTouch := preload("res://scripts/plant_walk/walk_touch.gd")
var touch_pad: WalkTouch
const MENU_SCENE := "res://scenes/main/03MiniGameChooesLevel.tscn"
const GRASS_A := preload("res://scenes/plant_walk/day_grass_light.png")
const GRASS_B := preload("res://scenes/plant_walk/day_grass_dark.png")
const PEA_PROJECTILE := preload("res://scenes/bullet/bullet_001_pea.tscn")
const CATTAIL_PROJECTILE := preload("res://scenes/plant_walk/lawn_cattail_spike.tscn")
const MELON_PROJECTILE := preload("res://scenes/bullet/bullet_012_melon.tscn")
const PROJECTILE_SPEED := 300.0
const ATTACK_SPEED_MULTIPLIER := 2.0
const PROJECTILE_RANGE := 2000.0
const PROJECTILE_Z_INDEX := 3999
const ATTACK_ACTIVE := &"parameters/OneShot/active"
const TILE_SIZE := Vector2i(80, 80)
const FLOWER_POT_VERTICAL_OFFSET := 2.0
# Largest rectangle shared by both textures at alpha >= 128.
const GRASS_CORE := Rect2(16.0, 18.0, 126.0, 129.0)
const STEP_TIME := 0.425
const BASIN_WHEEL_SWAY_PERIOD := 0.4
const BASIN_WHEEL_SWAY_DEGREES := 10.0
const ZOOM_STEP := 1.15
const MIN_ZOOM_FACTOR := 0.40
const MAX_ZOOM_FACTOR := 3.0
const MIN_GRID_SPACING_PX := 12.0
const GRID_LOD_FACTOR := 5
const BUCKET_ZOMBIE := preload("res://scenes/character/zombie/zombie_005_bucket.tscn")
const FOOTBALL_ZOMBIE := preload("res://scenes/character/zombie/zombie_008_football.tscn")
const CONE_ZOMBIE := preload("res://scenes/character/zombie/zombie_003_cone.tscn")
const DOOR_ZOMBIE := preload("res://scenes/character/zombie/zombie_007_screendoor.tscn")
const PAPER_ZOMBIE := preload("res://scenes/character/zombie/zombie_006_paper.tscn")
const LADDER_ZOMBIE := preload("res://scenes/character/zombie/zombie_022_ladder.tscn")
const FUME_RANGE := 350.0
const FUME_SCENE := preload("res://scenes/bullet/bullet_004_fume.tscn")
const FUME_START_CELL := Vector2i(5, 2)
const START_CELL := Vector2i(1, 1)
const CATTAIL_START_CELL := Vector2i(2, 1)
const MELON_START_CELL := Vector2i(4, 1)
const TORCH_START_CELL := Vector2i(5, 1)
const UMBRELLA_START_CELL := Vector2i(7, 1)
const CHERRY_START_CELL := Vector2i(3, 1)
const CherryPot := preload("res://scripts/plant_walk/cherry_pot.gd")
const SELECTION_BADGE_RISE := 36.0
const BADGE_BOB_DISTANCE := 10.0
const BADGE_BOB_PERIOD := 0.95
const BADGE_OUTLINE_WIDTH := 1.0
const BADGE_OUTLINE_COLOR := Color(0.025, 0.045, 0.065)
const BADGE_LABEL_SIZE := 24
const SELECTION_CORNER_SIZE := Vector2(26, 20)
const SELECTION_CORNER_THICKNESS := 7.5
const SELECTION_CORNER_INSET := 1.5
const SELECTION_CORNER_SPREAD := 3.0
const PEA_SELECTION_BOUNDS := Rect2(-34, -92, 68, 106)
const BASIN_SELECTION_BOUNDS := Rect2(-37, -53, 76, 68)
const CATTAIL_SELECTION_BOUNDS := Rect2(-42, -86, 84, 73)
const TORCH_SELECTION_BOUNDS := Rect2(-34, -98, 68, 112)
# P1 (pea), P2 (cattail), P3 (melon), P4 (torch), P5 (umbrella), P6 (cherry), P7 (lotus), P8 (coconut), P9 (fume), P10 (cob cannon).
const SELECTION_COLORS := [Color(0.97, 0.74, 0.24), Color(0.28, 0.65, 0.84), Color(0.45, 0.77, 0.33), Color(0.94, 0.43, 0.23), Color(0.18, 0.80, 0.65), Color(0.97, 0.23, 0.36), Color("#bc87ff"), Color("#efa766"), Color("#dc85ee"), Color("#ffda43")]
const SELECTION_HIGHLIGHTS := [Color(1.0, 0.91, 0.58), Color(0.62, 0.84, 0.93), Color(0.77, 0.94, 0.61), Color(1.0, 0.74, 0.51), Color(0.61, 1.0, 0.86), Color(1.0, 0.69, 0.73), Color("#ecd9ff"), Color("#ffe6bd"), Color("#ffdafa"), Color("#fff8ad")]
const SELECTION_SHADES := [Color(0.60, 0.35, 0.09, 0.86), Color(0.11, 0.40, 0.60, 0.86), Color(0.21, 0.46, 0.15, 0.86), Color(0.62, 0.20, 0.10, 0.86), Color(0.04, 0.42, 0.34, 0.86), Color(0.55, 0.06, 0.14, 0.86), Color("#7341a8db"), Color("#934717db"), Color("#853a9fdb"), Color("#a76a0bdb")]
const MAP_ROWS := [
	".........",
	".#####...",
	".....#...",
	".....#...",
	".........",
]

@export var selection_badge_font: Font
@export var show_selection_center_guide := false

@onready var terrain: Node2D = $Terrain
@onready var fume_pot: Node2D = $FumePot
@onready var fume: Plant011FumeShroom = $FumePot/FumeShroom
@onready var player: Node2D = $FlowerPot
@onready var water_basin: Node2D = $WaterBasin
@onready var melon_pot: Node2D = $MelonPot
@onready var umbrella_pot: Node2D = $UmbrellaPot
@onready var cherry_pot: CherryPot = $CherryPot
@onready var umbrella_leaf: Plant038UmbrellaLeaf = $UmbrellaPot/UmbrellaLeaf
@onready var torch_pot: Node2D = $TorchPot
@onready var torch_wood: Plant023TorchWood = $TorchPot/TorchWood
@onready var pea_shooter: Plant001PeaShooterSingle = $FlowerPot/PeaShooter
@onready var cattail: Plant044Cattail = $WaterBasin/Cattail
@onready var melon_pult: Plant040MelonPult = $MelonPot/MelonPult
@onready var lotus_pot: Node2D = $LotusPot
@onready var lotus: Plant067LotusFairy = $LotusPot/LotusFairy
const CoconutBall := preload("res://scripts/bullet/bullet_021_coconut.gd")
const CoconutAnim := preload("res://scripts/character/plant/coconut_anim.gd")
# 前院相邻格中心间距约为 80 × 100，探路按实际格距换算爆炸范围。
## 红框先按一格缩放 100×100 的原始内圈，再向炮口方向延伸一格。
const COCONUT_ZONE_SCALE := Vector2(TILE_SIZE) / Vector2(100.0, 100.0)
const COCONUT_SCENE := preload("res://scenes/bullet/bullet_021_coconut.tscn")
const LawnCob := preload("res://scripts/plant_walk/lawn_cob_cannon.gd")
@onready var cob: LawnCob = $CobCannon
var cob_bar: ProgressBar
@onready var cannon: Plant000Base = $Cannon
@onready var cannon_anim: CoconutAnim = $Cannon/AnimComponent
@onready var cannon_muzzle: Marker2D = $Cannon/Body/BodyCorrect/Marker2DBullet
@onready var cannon_bar: ProgressBar = $Cannon/Cooldown
var _preview_health: Dictionary[Plant000Base, ProgressBar] = {}
var _coconut_preview: CoconutBall
var _coconut_end_x: float
var _coconut_impact := Vector2.INF

@onready var pots: Array[Node2D] = [player, water_basin, melon_pot, torch_pot, umbrella_pot, cherry_pot, lotus_pot, cannon, fume_pot, cob]
@onready var pots_front_first: Array[Node2D] = pots.duplicate()
@onready var plants: Array[Plant000Base] = [pea_shooter, cattail, melon_pult, torch_wood, umbrella_leaf, cherry_pot.active_plant, lotus, cannon, fume, cob]
@onready var pot_cells: Dictionary[Node2D, Vector2i] = {
	player: START_CELL, water_basin: CATTAIL_START_CELL, melon_pot: MELON_START_CELL,
	torch_pot: TORCH_START_CELL, umbrella_pot: UMBRELLA_START_CELL, cherry_pot: CHERRY_START_CELL,
	lotus_pot: Vector2i(6, 1), cannon: Vector2i(8, 1), fume_pot: FUME_START_CELL, cob: Vector2i(1, 2),
}
@onready var selection_frame: Node2D = $SelectionFrame
@onready var selection_shadow: Node2D = $SelectionFrame/SoftShadow
@onready var selection_shadow_material := selection_shadow.material as ShaderMaterial
@onready var lower_selection_corners: Node2D = $SelectionFrame/LowerCorners
@onready var lower_selection_shadow: Node2D = $SelectionFrame/LowerCorners/SoftShadow
@onready var selection_badge: Node2D = $SelectionBadge
@onready var basin_left_wheel: Sprite2D = $WaterBasin/LeftWheel
@onready var basin_right_wheel: Sprite2D = $WaterBasin/RightWheel
@onready var grid_guides: Node2D = $Terrain/GridGuides
@onready var camera: Camera2D = $FlowerPot/Camera2D
@onready var default_camera_zoom: Vector2 = camera.zoom

var step_tweens: Dictionary[Node2D, Tween] = {}
var step_directions: Dictionary[Node2D, Vector2i] = {}
var basin_wheel_phase := 0.0
var visible_grid := Rect2i()
var grid_spacing := TILE_SIZE
var grid_pixel_size := Vector2.ONE
var painted_tiles: Dictionary[Vector2i, Sprite2D] = {}
var tile_draw_order: Array[Vector2i] = []
var is_camera_dragging := false
var selected_actor: Node2D
var _attack_held := false
var cattail_shot_target := Vector2.ZERO
class PultAim:
	var landing := Vector2.ZERO
	var enemy: Zombie000Base
	var manual := false
	var preview: Bullet000ParabolaBase
	var contact_offset: float

	func _init(scene: PackedScene) -> void:
		preview = scene.instantiate() as Bullet000ParabolaBase
		preview.configure_ground_throw(null, 0.0, Callable(), ATTACK_SPEED_MULTIPLIER)
		var collider := preview.get_node("Area2DAttack/CollisionShape2D") as CollisionShape2D
		contact_offset = Bullet000ParabolaBase.UMBRELLA_CONTACT_OFFSET_Y - collider.shape.get_rect().end.y


const RELAY_AIM_COLOR := Color("#ffcf51")
var _melon_aim: PultAim
var _lotus_aim: PultAim
var _preview_relay_enemy: Zombie000Base
var _shown_relay_enemy: Zombie000Base
@onready var aim_preview := Node2D.new()
var badge_bob_elapsed := 0.0
var selection_breath_amount := 0.0


func _ready() -> void:
	SoundManager.stop_bgm()
	get_window().focus_exited.connect(_stop_attack_hold)
	child_entered_tree.connect(_set_bullet_layer)
	cob.configure_lawn(Vector2(TILE_SIZE) * 3.0, ATTACK_SPEED_MULTIPLIER)
	cob_bar = cannon_bar.duplicate() as ProgressBar
	cob.add_child(cob_bar)
	cob_bar.position += _overhead_offset(cob)
	cob_bar.max_value = 1.0
	_prepare_manual_attacks()
	_setup_bar_preview()
	_melon_aim = PultAim.new(MELON_PROJECTILE)
	_lotus_aim = PultAim.new(preload("res://scenes/bullet/bullet_020_lotus_orb.tscn"))
	_lotus_aim.preview.configure_ground_throw(null, 0.0, _lawn_zombies, ATTACK_SPEED_MULTIPLIER)
	aim_preview.z_index = PROJECTILE_Z_INDEX - 1
	aim_preview.hide()
	add_child(aim_preview)
	aim_preview.draw.connect(_draw_aim_preview)
	for y in range(MAP_ROWS.size()):
		for x in range(MAP_ROWS[y].length()):
			var cell := Vector2i(x, y)
			if _is_grass_cell(cell):
				_plant_grass(cell)
	for pot in pots:
		pot.position = _cell_foot_position(pot_cells[pot], pot)
	umbrella_leaf.lane = _plant_row(umbrella_pot)
	cherry_pot.row = _plant_row(cherry_pot)
	cherry_pot.plant_changed.connect(func(plant: Plant000Base):
		plants[pots.find(cherry_pot)] = plant
	)
	_update_plant_order()
	_spawn_target(BUCKET_ZOMBIE, 10)
	_spawn_target(BUCKET_ZOMBIE, 9)
	_spawn_target(FOOTBALL_ZOMBIE, 11)
	_spawn_target(CONE_ZOMBIE, 12)
	_spawn_target(DOOR_ZOMBIE, 6, FUME_START_CELL.y)
	_spawn_target(PAPER_ZOMBIE, 7, FUME_START_CELL.y)
	_spawn_target(LADDER_ZOMBIE, 8, FUME_START_CELL.y)
	camera.position = _camera_cell_offset(player)
	grid_guides.draw.connect(_draw_grid_guides)
	selection_frame.draw.connect(_draw_selection_corners.bind(selection_frame, 1.0))
	selection_frame.draw.connect(_draw_selection_center_guide)
	lower_selection_corners.draw.connect(_draw_selection_corners.bind(lower_selection_corners, -1.0))
	selection_shadow_material.set_shader_parameter("tile_size", Vector2(TILE_SIZE))
	selection_shadow_material.set_shader_parameter("corner_size", SELECTION_CORNER_SIZE)
	selection_shadow_material.set_shader_parameter("corner_thickness", SELECTION_CORNER_THICKNESS)
	selection_shadow_material.set_shader_parameter("corner_inset", SELECTION_CORNER_INSET)
	selection_shadow.draw.connect(_draw_selection_corner_shadow.bind(selection_shadow, false))
	lower_selection_shadow.draw.connect(_draw_selection_corner_shadow.bind(lower_selection_shadow, true))
	selection_badge.draw.connect(_draw_selection_badge)
	_refresh_camera_view()
	# 工坊复用本场景的角色，但使用自己的 HUD，不能再创建一套摇杆。
	if $Interface.visible and WalkTouch.wanted():
		var pad := WalkTouch.new()
		$Interface.add_child(pad)
		install_touch(pad)
		pad.cycle.connect(_cycle_touch_actor)
		_set_selected_actor(player)


func install_touch(pad: WalkTouch) -> void:
	touch_pad = pad
	pad.fire.connect(_touch_fire)
	pad.tapped.connect(_touch_target)


func _cycle_touch_actor(step: int) -> void:
	var index := posmod(pots.find(selected_actor)+step,pots.size())
	_set_selected_actor(pots[index])


func _touch_actor_changed() -> void:
	touch_pad.stop_aim()
	if $Interface.visible:
		var labels := ["豌豆射手","猫尾草","西瓜投手","火炬树桩","叶子保护伞","樱桃炸弹","藕花仙子","椰子大炮","大喷菇","玉米加农炮"]
		var index := pots.find(selected_actor)
		touch_pad.caption = "P%d  %s" % [index+1,labels[index]]
	if selected_actor == cherry_pot:
		touch_pad.mode = WalkTouch.Mode.CHERRY
	elif selected_actor in [torch_pot, umbrella_pot]:
		touch_pad.mode = WalkTouch.Mode.PASSIVE
	elif selected_actor in [melon_pot,lotus_pot,cannon,cob]:
		touch_pad.mode = WalkTouch.Mode.THROW
	else:
		touch_pad.mode = WalkTouch.Mode.RAPID
	_face_selection_towards(_cursor_position())


func _touch_target(point: Vector2) -> void:
	if $Interface.visible:
		for actor in pots_front_first:
			if _hits_actor(actor,point):
				_set_selected_actor(actor)
				return
	if selected_actor == null or _hits_actor(selected_actor,point):
		return
	touch_pad.side = 1.0 if point.x >= selected_actor.get_global_transform_with_canvas().origin.x else -1.0
	if touch_pad.mode in [WalkTouch.Mode.THROW,WalkTouch.Mode.RAPID]:
		_try_manual_attack(point,true)


func _touch_fire() -> void:
	if selected_actor == cherry_pot:
		cherry_pot.detonate()
	elif selected_actor != null:
		_try_manual_attack(_cursor_position(),true)


func _spawn_target(scene: PackedScene, columns_from_start: int, row: int = START_CELL.y) -> void:
	var zombie := scene.instantiate() as Zombie000Base
	var death_state := &"Zombie_football_death" if scene == FOOTBALL_ZOMBIE else &"Death"
	if scene == PAPER_ZOMBIE:
		death_state = &"Zombie_paper_death"
	elif scene == LADDER_ZOMBIE:
		death_state = &"Zombie_ladder_death"
	zombie.lane = row
	zombie.position = _cell_foot_position(Vector2i(START_CELL.x + columns_from_start, row), player)
	# Keep the idle pose and movement disabled, but allow projectile hits.
	zombie.character_init_type = Character000Base.E_CharacterInitType.IsShow
	add_child(zombie)
	zombie.hurt_box_component.enable_component(ComponentNormBase.E_IsEnableFactor.InitType)
	# 探路没有种植格，啃咬目标由移动花盆的实际位置决定。
	zombie.attack_component.detect_component.set_process(false)
	zombie.hp_component.signal_hp_component_death.connect(
		zombie.attack_component.disable_component.bind(ComponentNormBase.E_IsEnableFactor.Death))
	if scene == BUCKET_ZOMBIE:
		var bucket := zombie.get_node("Body/BodyCorrect/Anim_bucket/Anim_bucket") as Sprite2D
		_attach_armor_hitbox(zombie, bucket, PackedVector2Array([
			Vector2(10, 32), Vector2(24, 3), Vector2(34, 1), Vector2(54, 5),
			Vector2(60, 11), Vector2(57, 43), Vector2(46, 50), Vector2(20, 45)
		]))
	elif scene == CONE_ZOMBIE:
		var cone := zombie.get_node("Body/BodyCorrect/Anim_cone/Anim_cone") as Sprite2D
		var shape := _attach_armor_hitbox(zombie, cone, _cone_outline(cone.texture))
		cone.texture_changed.connect(func():
			shape.set_deferred("polygon", _cone_outline(cone.texture))
		)
	var hp := zombie.hp_component as HpComponentZombie
	if hp.max_hp_armor2 > 0:
		hp.signal_armor2_death.connect(zombie.hide_debug_blue_rect)
	if zombie is Zombie022Ladder:
		# 移动花盆没有普通关卡的 PlantCell，靶子只保留持梯和破损表现。
		var ladder_attack := zombie.attack_component as AttackComponentZombieLadder
		ladder_attack.is_can_ladder = false
		hp.signal_hp_armor2_loss.connect(zombie._on_armor2_hp_loss)
		hp.signal_armor2_death.connect(zombie.drop_ladder)
	elif zombie is Zombie006Paper:
		hp.signal_armor2_death.connect(zombie.drop_paper)
	hp.is_can_look_hp = true  # Allow battle damage numbers while keeping the idle HP bar hidden.
	var stages := zombie.hp_stage_change_component
	hp.signal_hp_loss.connect(stages.judge_body_change)
	hp.signal_hp_armor1_loss.connect(stages.judge_body_change_armor.bind(true))
	hp.signal_hp_armor2_loss.connect(stages.judge_body_change_armor.bind(false))
	hp.signal_zombie_hp_loss.connect(_flash_target.bind(zombie))
	hp.signal_hp_component_death.connect(func():
		zombie.character_death()
		# The idle state has no transition to Death.
		zombie.is_idle = false
		zombie.anim_component.animation_tree.get("parameters/StateMachine/playback").start(death_state)
	)


# 在路障贴图的局部坐标里描边，受损后跟随弯折的锥尖。
func _cone_outline(texture: Texture2D) -> PackedVector2Array:
	if texture == preload("res://assets/reanim/Zombie_cone2.png"):
		return PackedVector2Array([
			Vector2(2, 40), Vector2(13, 34), Vector2(24, 17), Vector2(33, 10),
			Vector2(54, 7), Vector2(57, 13), Vector2(44, 27), Vector2(44, 39),
			Vector2(52, 45), Vector2(32, 55)
		])
	if texture == preload("res://assets/reanim/Zombie_cone3.png"):
		return PackedVector2Array([
			Vector2(2, 40), Vector2(13, 34), Vector2(23, 18), Vector2(32, 18),
			Vector2(33, 9), Vector2(55, 14), Vector2(58, 20), Vector2(44, 19),
			Vector2(42, 35), Vector2(51, 46), Vector2(32, 55)
		])
	return PackedVector2Array([
		Vector2(2, 40), Vector2(13, 34), Vector2(36, 2), Vector2(45, 3),
		Vector2(44, 39), Vector2(52, 45), Vector2(32, 55)
	])


func _attach_armor_hitbox(zombie: Zombie000Base, armor: Sprite2D, outline: PackedVector2Array) -> CollisionPolygon2D:
	# 与身体共用受击区，避免同一发对头部防具和身体分别结算。
	var shape := CollisionPolygon2D.new()
	shape.polygon = outline
	zombie.hurt_box_component.hurt_box_real.add_child(shape)
	var follow := RemoteTransform2D.new()
	armor.add_child(follow)
	follow.remote_path = follow.get_path_to(shape)
	shape.global_transform = armor.global_transform
	shape.disabled = not armor.is_visible_in_tree()
	armor.visibility_changed.connect(func():
		shape.set_deferred("disabled", not armor.is_visible_in_tree())
	)
	return shape


func _flash_target(damage: int, zombie: Zombie000Base) -> void:
	if damage <= 0:
		return
	zombie.body.modulate = Color(1.8, 1.8, 1.8)
	zombie.create_tween().tween_property(zombie.body, "modulate", Color.WHITE, 0.12)


# 调试时沿用樱桃的双条样式和相对格子的高度，不给其他植物增加冷却。
func _setup_bar_preview() -> void:
	if not cherry_pot.debug_show_both_bars:
		return
	for i in pots.size():
		var actor := pots[i]
		if actor == cherry_pot:
			continue
		var offset := _cell_foot_position(Vector2i.ZERO, cherry_pot) - _cell_foot_position(Vector2i.ZERO, actor)
		offset += _overhead_offset(actor)
		var health := cherry_pot.health_bar.duplicate() as ProgressBar
		actor.add_child(health)
		health.position = cherry_pot.health_bar.position + offset
		health.max_value = plants[i].hp_component.max_hp
		health.value = plants[i].hp_component.curr_hp
		health.show()
		_preview_health[plants[i]] = health
		if actor != cannon and actor != cob:
			var blue := cherry_pot.bar.duplicate() as ProgressBar
			actor.add_child(blue)
			blue.position = cherry_pot.bar.position + offset
			blue.value = blue.max_value
			blue.show()


func _prepare_manual_attacks() -> void:
	_coconut_preview = _make_lawn_coconut()
	cannon_anim.update_anim_speed_scale(ATTACK_SPEED_MULTIPLIER)
	cannon_anim.rest_seconds = cannon_bar.max_value
	cannon_anim.wake_after_cooldown = true
	# 先更新冷却再绘制读条，避免抬头时读条还差一帧。
	cannon_anim.process_priority = process_priority - 1
	cannon_anim.resume_anim()
	cannon_anim.launch.connect(_launch_coconut)
	# 探路只允许左键起手。关闭索敌触发的延迟首发和后续冷却循环。
	var lotus_attack := lotus.attack_component
	lotus_attack.update_is_attack_factors(false, AttackComponentBase.E_IsAttackFactors.Character)
	lotus_attack.detect_component.set_process(false)
	lotus_attack.bullets = self
	lotus.anim_attack.speed_scale = ATTACK_SPEED_MULTIPLIER
	torch_wood.bullets = self
	torch_wood.upgrade_speed_multiplier = ATTACK_SPEED_MULTIPLIER
	melon_pult.attack_component.manual_shot_handler = _launch_melon
	var melon_tree := melon_pult.attack_component.animation_tree
	var melon_shot_speed: float = melon_tree.get("parameters/TimeScale 2/scale")
	melon_tree.set("parameters/TimeScale 2/scale", melon_shot_speed * ATTACK_SPEED_MULTIPLIER)
	# 展示模式不会运行普通关卡的粒子初始化。
	for particle in fume.bullet_fx.get_children():
		if particle is GPUParticles2D:
			fume.all_bullet_fx.append(particle)
			particle.speed_scale = ATTACK_SPEED_MULTIPLIER
	fume.attack_component.manual_shot_handler = _launch_fume
	var fume_tree := fume.attack_component.animation_tree
	var fume_speed: float = fume_tree.get("parameters/TimeScale 2/scale")
	fume_tree.set("parameters/TimeScale 2/scale", fume_speed * ATTACK_SPEED_MULTIPLIER)
	pea_shooter.attack_component.manual_shot_handler = _launch_pea
	var pea_tree := pea_shooter.attack_component.animation_tree
	var pea_shot_speed: float = pea_tree.get("parameters/TimeScale 2/scale")
	pea_tree.set("parameters/TimeScale 2/scale", pea_shot_speed * ATTACK_SPEED_MULTIPLIER)
	cattail.attack_component.manual_shot_handler = _launch_projectile.bind(
		cattail.attack_component)

	# The regular cattail attack plays the clip twice. Use a single clip for this scene.
	var tree := cattail.attack_component.animation_tree
	var blend := tree.tree_root.duplicate(true) as AnimationNodeBlendTree
	var shot := AnimationNodeAnimation.new()
	shot.animation = &"Cattail_shooting"
	blend.disconnect_node(&"TimeScale 2", 0)
	blend.add_node(&"LawnSingleShot", shot)
	blend.connect_node(&"TimeScale 2", 0, &"LawnSingleShot")
	var playback_speed: float = tree.get("parameters/TimeScale/scale")
	# 按豌豆的单发时长换算，只调整猫尾草的射击动作，保留待机速度。
	var pea_rate: float = pea_tree.get("parameters/TimeScale/scale") * pea_tree.get("parameters/TimeScale 2/scale")
	var interval := pea_tree.get_animation(&"Head_Attack").length / pea_rate
	var shot_speed := tree.get_animation(shot.animation).length / (interval * playback_speed)
	tree.tree_root = blend
	tree.set("parameters/TimeScale/scale", playback_speed)
	tree.set("parameters/TimeScale 2/scale", shot_speed)


func _update_grid_guides() -> void:
	var viewport_to_grid := grid_guides.get_global_transform_with_canvas().affine_inverse()
	var grid_view: Rect2 = viewport_to_grid * get_viewport_rect()
	var screen_scale := grid_guides.get_screen_transform().get_scale().abs()
	if screen_scale.x <= 0.0 or screen_scale.y <= 0.0:
		return
	# Coarser guides share the same origin and remain aligned with individual cells.
	var spacing := TILE_SIZE
	while minf(spacing.x * screen_scale.x, spacing.y * screen_scale.y) < MIN_GRID_SPACING_PX:
		spacing *= GRID_LOD_FACTOR
	# Include padding for the frame between redraws.
	var first := (Vector2i((grid_view.position / Vector2(spacing)).floor()) - Vector2i.ONE) * spacing
	var last := (Vector2i((grid_view.end / Vector2(spacing)).ceil()) + Vector2i.ONE) * spacing
	var bounds := Rect2i(first, last - first)
	# Keep the stroke one screen pixel wide at every zoom and window size.
	var pixel_size := Vector2.ONE / screen_scale
	if bounds != visible_grid or spacing != grid_spacing or not grid_pixel_size.is_equal_approx(pixel_size):
		visible_grid = bounds
		grid_spacing = spacing
		grid_pixel_size = pixel_size
		grid_guides.queue_redraw()


func _draw_grid_guides() -> void:
	var first := visible_grid.position
	var last := visible_grid.end
	var color := Color(0.79, 0.93, 1.0, 0.6)
	for x in range(first.x, last.x + 1, grid_spacing.x):
		grid_guides.draw_line(Vector2(x, first.y), Vector2(x, last.y), color, grid_pixel_size.x, true)
	for y in range(first.y, last.y + 1, grid_spacing.y):
		grid_guides.draw_line(Vector2(first.x, y), Vector2(last.x, y), color, grid_pixel_size.y, true)


func _selection_size() -> Vector2:
	return Vector2(TILE_SIZE.x * 2 if selected_actor == cob else TILE_SIZE.x, TILE_SIZE.y)


func _draw_selection_corners(canvas: Node2D, vertical_sign: float) -> void:
	var slot := pots.find(selected_actor)
	var fill: Color = SELECTION_COLORS[slot]
	var highlight: Color = SELECTION_HIGHLIGHTS[slot]
	var inner_shade: Color = SELECTION_SHADES[slot]
	var thickness := SELECTION_CORNER_THICKNESS
	var corner := PackedVector2Array([
		Vector2.ZERO, Vector2(SELECTION_CORNER_SIZE.x, 0),
		Vector2(SELECTION_CORNER_SIZE.x, thickness), Vector2(thickness, thickness),
		Vector2(thickness, SELECTION_CORNER_SIZE.y), Vector2(0, SELECTION_CORNER_SIZE.y),
	])
	var border := corner.duplicate()
	border.append(corner[0])
	var inner_edge := PackedVector2Array([Vector2(25, 6), Vector2(6, 6), Vector2(6, 19)])
	var outer_highlight := PackedVector2Array([Vector2(2, 17), Vector2(2, 2), Vector2(24, 2)])
	var tile_size := _selection_size()
	var inset := Vector2.ONE * (SELECTION_CORNER_INSET - SELECTION_CORNER_SPREAD * selection_breath_amount)
	for horizontal_sign: float in [1.0, -1.0]:
		var signs := Vector2(horizontal_sign, vertical_sign)
		var origin := tile_size * (Vector2.ONE - signs) * 0.5 + inset * signs
		var transform := Transform2D(Vector2(signs.x, 0), Vector2(0, signs.y), origin)
		canvas.draw_set_transform_matrix(transform)
		canvas.draw_colored_polygon(corner, fill)
		canvas.draw_polyline(inner_edge, inner_shade, 1.9, true)
		canvas.draw_polyline(outer_highlight, Color(highlight, 0.90), 1.0, true)
		canvas.draw_polyline(border, Color(0.025, 0.045, 0.065), 1.0, true)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_selection_corner_shadow(canvas: Node2D, bottom: bool) -> void:
	var bounds := Rect2(Vector2.ZERO, _selection_size()).grow(7.0 + SELECTION_CORNER_SPREAD)
	bounds.size.y *= 0.5
	if bottom:
		bounds.position.y += bounds.size.y
	canvas.draw_rect(bounds, Color.WHITE)


func _draw_selection_center_guide() -> void:
	if not show_selection_center_guide:
		return
	var center_x := _selection_size().x * 0.5
	selection_frame.draw_line(Vector2(center_x, 0), Vector2(center_x, TILE_SIZE.y),
		Color(0.92, 0.97, 1.0, 0.75), 1.0, true)


func _draw_selection_badge() -> void:
	var slot := pots.find(selected_actor)
	var fill: Color = SELECTION_COLORS[slot]
	var highlight: Color = SELECTION_HIGHLIGHTS[slot]
	var arrow_offset := Vector2(0, 5)
	var arrow := PackedVector2Array([Vector2(-13, -13), Vector2(13, -13), Vector2.ZERO])
	# Inset the three edges by the same amount on the 45-degree sides and flat top.
	var inset := BADGE_OUTLINE_WIDTH * (1.0 + sqrt(2.0))
	var face := PackedVector2Array([
		Vector2(-13 + inset, -13 + BADGE_OUTLINE_WIDTH),
		Vector2(13 - inset, -13 + BADGE_OUTLINE_WIDTH),
		Vector2(0, -BADGE_OUTLINE_WIDTH * sqrt(2.0)),
	])
	selection_badge.draw_set_transform(arrow_offset)
	selection_badge.draw_colored_polygon(arrow, BADGE_OUTLINE_COLOR)
	selection_badge.draw_colored_polygon(face, fill)
	selection_badge.draw_rect(Rect2(-8, -11, 16, 0.9), highlight)
	selection_badge.draw_set_transform(Vector2.ZERO)
	_draw_selection_badge_label("P%d" % (slot + 1), Color(0.34, 0.71, 0.91) if selected_actor == water_basin else fill)


func _draw_selection_badge_label(text: String, fill: Color) -> void:
	var width := selection_badge_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_LABEL_SIZE).x
	var baseline := Vector2(-width * 0.5, -9)
	# Draw the scalable glyph silhouette around the fill so the outline stays visible at 1 px.
	for index in range(8):
		var offset := Vector2.RIGHT.rotated(index * TAU / 8.0) * BADGE_OUTLINE_WIDTH
		selection_badge.draw_string(selection_badge_font, baseline + offset, text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_LABEL_SIZE, BADGE_OUTLINE_COLOR)
	selection_badge.draw_string(selection_badge_font, baseline, text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, BADGE_LABEL_SIZE, fill)


func _plant_row(actor: Node2D) -> int:
	# Use the cell center during a step, ignoring the pot and basin artwork offsets.
	var center_y := actor.position.y - _cell_foot_position(Vector2i.ZERO, actor).y + TILE_SIZE.y * 0.5
	return floori(center_y / TILE_SIZE.y)


func _plant_in_front(a: Node2D, b: Node2D) -> bool:
	var row_a := _plant_row(a)
	var row_b := _plant_row(b)
	if row_a != row_b:
		return row_a > row_b
	if a == selected_actor or b == selected_actor:
		return a == selected_actor and a != b
	if a.position.x != b.position.x:
		return a.position.x < b.position.x
	return pots.find(a) > pots.find(b)


func _update_plant_order() -> void:
	# Only reorder the sibling nodes. The pots array defines permanent player IDs.
	pots_front_first.sort_custom(_plant_in_front)
	var front_index := 0
	for actor in pots:
		front_index = maxi(front_index, actor.get_index())
	for actor in pots_front_first:
		if actor.get_index() != front_index:
			move_child(actor, front_index)
		front_index -= 1


func _select_plant_at(viewport_point: Vector2) -> void:
	for actor in pots_front_first:
		if _hits_actor(actor, viewport_point):
			_set_selected_actor(actor)
			return
	_begin_attack_hold(viewport_point)


func _hits_actor(actor: Node2D, viewport_point: Vector2) -> bool:
	var point := actor.get_global_transform_with_canvas().affine_inverse() * viewport_point
	if actor == cob:
		return Rect2(-40, -80, 160, 87).has_point(point) or _hits_plant_sprite(cob, viewport_point)
	if actor == cannon:
		return Rect2(-39, -76, 80, 81).has_point(point)
	if actor == lotus_pot:
		return BASIN_SELECTION_BOUNDS.has_point(point) or Rect2(-35, -103, 70, 72).has_point(point)
	if actor == torch_pot:
		return TORCH_SELECTION_BOUNDS.has_point(point)
	if actor == fume_pot or actor == melon_pot or actor == umbrella_pot or actor == cherry_pot:
		return BASIN_SELECTION_BOUNDS.has_point(point) or _hits_plant_sprite(plants[pots.find(actor)], viewport_point)
	if actor == water_basin:
		return BASIN_SELECTION_BOUNDS.has_point(point) or (cattail.is_visible_in_tree() and CATTAIL_SELECTION_BOUNDS.has_point(point))
	return PEA_SELECTION_BOUNDS.has_point(point)


func _hits_plant_sprite(plant: Plant000Base, viewport_point: Vector2) -> bool:
	for part in plant.get_node("Body/BodyCorrect").get_children():
		if part is Sprite2D and part.is_visible_in_tree():
			var point: Vector2 = part.get_global_transform_with_canvas().affine_inverse() * viewport_point
			if part.get_rect().has_point(point) and part.is_pixel_opaque(point):
				return true
	return false


func _set_selected_actor(target: Node2D) -> void:
	if selected_actor != target:
		_stop_attack_hold()
		selected_actor = target
		if touch_pad:
			_touch_actor_changed()
		selection_shadow_material.set_shader_parameter("tile_size", _selection_size())
		selection_shadow.queue_redraw()
		lower_selection_shadow.queue_redraw()
		_preview_relay_enemy = null
		_shown_relay_enemy = null
		_update_plant_order()
		badge_bob_elapsed = 0.0
		_update_selection_breathing()
		selection_badge.queue_redraw()
	_update_selection_frame()
	if selected_actor != null:
		_follow_camera(selected_actor)
		if touch_pad:
			_face_selection_towards(_cursor_position())


# 仅攻击点击开启连发，按住选中植物的那一击不会开火。
func _begin_attack_hold(viewport_point: Vector2, free_aim := false) -> void:
	if selected_actor == null or selected_actor in [torch_pot, umbrella_pot, cherry_pot]:
		return
	_attack_held = true
	_try_manual_attack(viewport_point, free_aim)


func _stop_attack_hold() -> void:
	_attack_held = false


func _try_manual_attack(viewport_point: Vector2, free_aim: bool) -> void:
	if selected_actor == cob:
		if cob.is_bullet:
			cob.attack_start(get_viewport().get_canvas_transform().affine_inverse() * viewport_point)
		return
	if selected_actor == cannon:
		if cannon_anim.can_fire():
			_face_selection_towards(viewport_point)
			var mouse := get_viewport().get_canvas_transform().affine_inverse() * viewport_point
			_coconut_end_x = _cannon_endpoint(mouse.x) if free_aim else cannon_muzzle.global_position.x + _cannon_side() * PROJECTILE_RANGE
			cannon_anim.fire()
		return
	if selected_actor == lotus_pot:
		if lotus.anim_attack.visible:
			return
		_face_selection_towards(viewport_point)
		_prepare_pult_aim(_lotus_aim, viewport_point, free_aim)
		lotus.lane = _plant_row(lotus_pot)
		var shot := lotus.attack_component
		shot.last_target_enemy = null
		shot.last_target_enemy_global_pos = to_global(_lotus_aim.landing)
		shot.signal_attack_anim.emit()
		return
	var plant := plants[pots.find(selected_actor)]
	var attack := plant.get_node("AttackComponent") as AttackComponentBulletBase
	var tree := attack.animation_tree
	if tree.get(ATTACK_ACTIVE) or tree.get(attack.attack_para) != AnimationNodeOneShot.ONE_SHOT_REQUEST_NONE:
		return
	_face_selection_towards(viewport_point)
	if selected_actor == water_basin:
		cattail_shot_target = get_global_transform_with_canvas().affine_inverse() * viewport_point
	elif selected_actor == melon_pot:
		_prepare_pult_aim(_melon_aim, viewport_point, free_aim)
	tree.set(attack.attack_para, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _prepare_pult_aim(aim: PultAim, viewport_point: Vector2, free_aim: bool) -> void:
	aim.landing = _pult_target(viewport_point)
	aim.enemy = null
	aim.manual = false
	if not free_aim:
		aim.enemy = _nearest_forward_enemy(_plant_row(selected_actor), selected_actor, plants[pots.find(selected_actor)])
	elif _aims_at_umbrella(aim.landing):
		if _valid_relay_hint(_shown_relay_enemy):
			aim.enemy = _shown_relay_enemy
		elif _valid_relay_hint(_preview_relay_enemy):
			aim.enemy = _preview_relay_enemy
		aim.manual = is_instance_valid(aim.enemy)
	if is_instance_valid(aim.enemy):
		aim.landing.x = to_local(aim.enemy.hurt_box_component.global_position).x


func _active_aim() -> PultAim:
	return _lotus_aim if selected_actor == lotus_pot else _melon_aim


func _pult_target(viewport_point: Vector2) -> Vector2:
	var click := get_global_transform_with_canvas().affine_inverse() * viewport_point
	return Vector2(click.x, terrain.position.y + (_plant_row(selected_actor) + 0.5) * TILE_SIZE.y)


# 右键瞄准投影到本行，瞄准圈落在保护伞所在格时才尝试接力。
func _aims_at_umbrella(landing: Vector2) -> bool:
	if umbrella_leaf.lane != _plant_row(selected_actor) or umbrella_leaf.is_death or umbrella_leaf.is_queued_for_deletion():
		return false
	return absf(landing.x - umbrella_pot.position.x) <= TILE_SIZE.x * 0.5 \
		and not is_equal_approx(umbrella_pot.position.x, selected_actor.position.x)


func _valid_relay_hint(enemy: Variant) -> bool:
	return is_instance_valid(enemy) and _active_aim().preview.can_relay_to(enemy, _plant_row(selected_actor),
		umbrella_leaf.projectile_head_position().x, selected_actor.global_position.x)


func _exit_tree() -> void:
	if is_instance_valid(_coconut_preview):
		_coconut_preview.free()
	for aim in [_melon_aim, _lotus_aim]:
		if aim != null and is_instance_valid(aim.preview):
			aim.preview.free()


func _physics_process(_delta: float) -> void:
	cherry_pot.update_bites(_lawn_zombies())
	if selected_actor == cannon and _aim_button_down():
		var origin := cannon_muzzle.global_position
		var end := Vector2(_cannon_endpoint(to_global(_cursor_local()).x), origin.y)
		_coconut_impact = _coconut_preview.lawn_impact(get_world_2d().direct_space_state, origin, end, _plant_row(cannon)).point
	else:
		_coconut_impact = Vector2.INF
	# 只在物理帧计算溅射覆盖。攻击动画期间保留这一发的指向。
	_preview_relay_enemy = null
	if selected_actor not in [melon_pot, lotus_pot] or not _aim_button_down():
		_shown_relay_enemy = null
		return
	var landing := _pult_target(_cursor_position())
	if not _aims_at_umbrella(landing):
		_shown_relay_enemy = null
		return
	var aim := _active_aim()
	var attacking := lotus.anim_attack.visible if selected_actor == lotus_pot else bool(melon_pult.attack_component.animation_tree.get(ATTACK_ACTIVE))
	if aim.manual and attacking and _valid_relay_hint(aim.enemy):
		_preview_relay_enemy = aim.enemy
		return
	var contact := umbrella_leaf.projectile_head_position() + Vector2.DOWN * aim.contact_offset
	_preview_relay_enemy = _active_aim().preview.choose_umbrella_target(_lawn_zombies(), _plant_row(selected_actor),
		contact, selected_actor.global_position.x)


func _nearest_forward_enemy(row: int, pot: Node2D, shooter: Plant000Base) -> Zombie000Base:
	var facing := signf(shooter.body.transform.determinant())
	var nearest := INF
	var target: Zombie000Base
	# 普通点击只锁定本行前方最近的活僵尸。
	for zombie in _lawn_zombies():
		if zombie.lane != row or zombie.is_death or zombie.is_hypno or zombie.is_queued_for_deletion():
			continue
		var distance := (zombie.position.x - pot.position.x) * facing
		if distance > 0.0 and distance < nearest:
			nearest = distance
			target = zombie
	return target


func _update_aim_preview() -> void:
	aim_preview.visible = (
		(selected_actor == fume_pot or selected_actor == player or selected_actor in [melon_pot, lotus_pot, cannon, cob] or selected_actor == water_basin)
		and _aim_button_down()
		and get_viewport_rect().has_point(_cursor_position())
	)
	if aim_preview.visible:
		aim_preview.queue_redraw()


func _pea_direction() -> Vector2:
	return Vector2(signf(pea_shooter.body.transform.determinant()), 0)


func _cattail_direction(origin: Vector2, target: Vector2) -> Vector2:
	var aim := origin.direction_to(target)
	if aim.is_zero_approx():
		return Vector2(signf(cattail.body.transform.determinant()), 0)
	return aim


func _draw_aim_preview() -> void:
	var unit := 1.0 / get_viewport().get_canvas_transform().get_scale().x
	if selected_actor == cob:
		var point := _cursor_local()
		_draw_aim_ring(point, unit)
		_draw_blast_rect(Rect2(point - cob.blast_size * 0.5, cob.blast_size), Color("#ffda43"), unit)
	elif selected_actor == cannon:
		_draw_coconut_preview(unit)
	elif selected_actor == fume_pot:
		var origin := to_local(fume.attack_component.markers_2d_bullet[0].global_position)
		_draw_linear_preview(origin, Vector2(signf(fume.body.transform.determinant()), 0), unit, FUME_RANGE)
	elif selected_actor == player:
		var origin := to_local(pea_shooter.attack_component.markers_2d_bullet[0].global_position)
		_draw_linear_preview(origin, _pea_direction(), unit)
	elif selected_actor == water_basin:
		var origin := to_local(cattail.attack_component.markers_2d_bullet[0].global_position)
		_draw_linear_preview(origin, _cattail_direction(origin, _cursor_local()), unit)
	elif selected_actor in [melon_pot, lotus_pot]:
		_draw_pult_preview(unit)


func _cannon_side() -> float:
	return signf(cannon.body.transform.determinant())


func _cannon_endpoint(mouse_x: float) -> float:
	var x := cannon_muzzle.global_position.x
	var side := _cannon_side()
	return x + side * clampf((mouse_x - x) * side, 0.0, PROJECTILE_RANGE)


func _make_lawn_coconut() -> CoconutBall:
	var ball := COCONUT_SCENE.instantiate() as CoconutBall
	ball.speed *= ATTACK_SPEED_MULTIPLIER
	ball.rotation_period /= ATTACK_SPEED_MULTIPLIER
	ball.configure_blast_zones(Vector2(TILE_SIZE), COCONUT_ZONE_SCALE)
	return ball


# 红蓝框共用本行中心，炮口和白色瞄准线仍按原高度平射。
func _align_coconut_zones(ball: CoconutBall, row: int, shot_y: float) -> void:
	var offset_y := terrain.position.y + (row + 0.5) * TILE_SIZE.y - shot_y
	ball.get_node("inner/CollisionShape2D").position.y = offset_y
	ball.get_node("outer/CollisionShape2D").position.y = offset_y


func _launch_coconut() -> void:
	var ball := _make_lawn_coconut()
	var side := _cannon_side()
	ball.init_bullet({
		Bullet000Base.E_InitParasAttr.Position: to_local(cannon_muzzle.global_position),
		Bullet000Base.E_InitParasAttr.BulletLane: _plant_row(cannon),
		Bullet000Base.E_InitParasAttr.Direction: Vector2(side, 0.0),
	})
	_align_coconut_zones(ball, ball.lane, ball.position.y)
	ball.lawn_end_x = _cannon_endpoint(_coconut_end_x)
	ball.get_node("inner").scale.x = side
	ball.damage_source = Global.make_plant_damage_source(cannon.plant_type)
	add_child(ball)
	SoundManager.play_character_SFX(&"Throw")


func _draw_coconut_preview(unit: float) -> void:
	if not _coconut_impact.is_finite():
		return
	var origin := to_local(cannon_muzzle.global_position)
	var impact := to_local(_coconut_impact)
	var step := 16.0 * unit
	var distance := step
	while distance < origin.distance_to(impact) - 12.0 * unit:
		_draw_aim_dot(origin.move_toward(impact, distance), unit)
		distance += step
	_draw_aim_ring(impact, unit)
	_align_coconut_zones(_coconut_preview, _plant_row(cannon), impact.y)
	_draw_blast_zone(impact, _coconut_preview.get_node("outer/CollisionShape2D"), Color("#65c7ff"), unit)
	_draw_blast_zone(impact, _coconut_preview.get_node("inner/CollisionShape2D"), Color("#ff6555"), unit)


func _draw_blast_zone(impact: Vector2, collider: CollisionShape2D, color: Color, unit: float) -> void:
	var center := impact + collider.position * Vector2(_cannon_side(), 1.0)
	var rect := collider.shape.get_rect()
	rect.position += center
	_draw_blast_rect(rect, color, unit)


func _draw_blast_rect(rect: Rect2, color: Color, unit: float) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		aim_preview.draw_dashed_line(a, b, Color(0.06, 0.08, 0.1, 0.7), 4.0 * unit, 7.0 * unit)
		aim_preview.draw_dashed_line(a, b, color, 2.0 * unit, 7.0 * unit)


func _draw_linear_preview(origin: Vector2, direction: Vector2, unit: float, reach := PROJECTILE_RANGE) -> void:
	# Project the cursor onto the shot so the pea reticle stays at muzzle height.
	var aim_distance := clampf((_cursor_local() - origin).dot(direction), 0.0, reach)
	var distance := 16.0 * unit
	while distance < reach:
		if absf(distance - aim_distance) > 13.0 * unit:
			_draw_aim_dot(origin + direction * distance, unit, 1.0 if distance < aim_distance else 0.45)
		distance += 16.0 * unit
	_draw_aim_ring(origin + direction * aim_distance, unit)


func _draw_pult_preview(unit: float) -> void:
	var aim := _active_aim()
	var marker: Marker2D = lotus.attack_component.markers_2d_bullet[0] if selected_actor == lotus_pot else melon_pult.attack_component.markers_2d_bullet[0]
	var origin := marker.global_position
	var landing := _pult_target(_cursor_position())
	_shown_relay_enemy = null
	if not _aims_at_umbrella(landing) or not _valid_relay_hint(_preview_relay_enemy):
		_draw_pult_arc(origin, to_global(landing), unit)
		return
	_shown_relay_enemy = _preview_relay_enemy
	var contact := umbrella_leaf.projectile_head_position() + Vector2.DOWN * aim.contact_offset
	var target := Bullet000ParabolaBase.default_aim_global_pos(_shown_relay_enemy)
	var launch := Bullet000ParabolaBase.umbrella_launch_speed(contact, target, aim.preview.parabola_height, aim.preview.speed)
	var rise := launch * launch / (2.0 * Bullet000ParabolaBase.UMBRELLA_GRAVITY)
	_draw_pult_arc(origin, contact, unit)
	_draw_pult_arc(contact, target, unit, rise, RELAY_AIM_COLOR)


func _draw_pult_arc(origin: Vector2, target: Vector2, unit: float,
		rise := Bullet000ParabolaBase.LawnArc.RISE, tint := Color.WHITE) -> void:
	var arc := Bullet000ParabolaBase.LawnArc.new(origin, target, rise)
	# 按屏幕间距绘制实际弹道，避免瞄准点在顶端堆叠。
	var spacing := maxf(16.0 * unit, origin.distance_to(target) / 160.0)
	var previous := origin
	var gap := 0.0 if tint == Color.WHITE else spacing
	for i in range(1, 65):
		var point := arc.sample(arc.duration * i / 64.0)
		var length := previous.distance_to(point)
		while gap < length:
			var dot := previous.lerp(point, gap / length)
			if dot.distance_to(target) > 13.0 * unit:
				_draw_aim_dot(to_local(dot), unit, 1.0, tint)
			gap += spacing
		gap -= length
		previous = point
	_draw_aim_ring(to_local(target), unit, tint)


func _draw_aim_dot(point: Vector2, unit: float, opacity := 1.0, tint := Color.WHITE) -> void:
	var outline := Color(0.06, 0.16, 0.08, 0.65 * opacity)
	aim_preview.draw_circle(point, 4.0 * unit, outline, true, -1, true)
	aim_preview.draw_circle(point, 2.7 * unit, Color(tint, opacity), true, -1, true)


func _draw_aim_ring(landing: Vector2, unit: float, tint := Color.WHITE) -> void:
	var outline := Color(0.06, 0.16, 0.08, 0.65)
	aim_preview.draw_arc(landing, 9 * unit, 0, TAU, 32, outline, 5 * unit, true)
	aim_preview.draw_arc(landing, 9 * unit, 0, TAU, 32, tint, 2 * unit, true)
	aim_preview.draw_circle(landing, 3 * unit, tint, true, -1, true)


func _set_bullet_layer(node: Node) -> void:
	if node is Bullet000Base:
		node.z_index = PROJECTILE_Z_INDEX
	if node is Bullet020LotusOrb:
		# child_entered_tree 早于水球的 _ready，先提供本关的目标列表。
		_configure_pult_throw(node, lotus_pot, _lotus_aim)
		node.max_distance = INF


func _launch_melon() -> void:
	var attack := melon_pult.attack_component
	var melon := MELON_PROJECTILE.instantiate() as Bullet012Melon
	melon.max_distance = INF
	melon.init_bullet({
		Bullet000Base.E_InitParasAttr.Position: to_local(attack.markers_2d_bullet[0].global_position),
		Bullet000Base.E_InitParasAttr.BulletLane: floori((_melon_aim.landing.y - terrain.position.y) / TILE_SIZE.y),
		Bullet000Base.E_InitParasAttr.EnemyGloPos: to_global(_melon_aim.landing),
	})
	melon.damage_source = Global.make_plant_damage_source(melon_pult.plant_type)
	_configure_pult_throw(melon, melon_pot, _melon_aim)
	add_child(melon)
	attack.play_throw_sfx()


func _configure_pult_throw(projectile: Bullet000ParabolaBase, pot: Node2D, aim: PultAim) -> void:
	var relay := umbrella_leaf if _can_relay(projectile.lane, pot, aim) else null
	var locked: Zombie000Base
	if aim.manual and relay != null and is_instance_valid(aim.enemy):
		locked = aim.enemy
	projectile.configure_ground_throw(relay, pot.global_position.x, _lawn_zombies, ATTACK_SPEED_MULTIPLIER, locked)


func _can_relay(row: int, pot: Node2D, aim: PultAim) -> bool:
	if aim.manual:
		# 即使蓄力时原目标阵亡，也先送到伞上，由伞重新选敌。
		return umbrella_leaf.lane == row and _plant_row(pot) == row and not umbrella_leaf.is_death
	if not is_instance_valid(aim.enemy) or aim.enemy.is_death or aim.enemy.is_queued_for_deletion():
		return false
	if aim.enemy.lane != row or umbrella_leaf.lane != row or _plant_row(pot) != row:
		return false
	var source_x := pot.global_position.x
	var target_x := aim.enemy.global_position.x
	var umbrella_x := umbrella_leaf.global_position.x
	return umbrella_x > minf(source_x, target_x) and umbrella_x < maxf(source_x, target_x)


func _lawn_zombies() -> Array[Zombie000Base]:
	var zombies: Array[Zombie000Base] = []
	for child in get_children():
		if child is Zombie000Base:
			zombies.append(child)
	return zombies


func _launch_fume() -> void:
	# 每次出手只同步一次喷雾和孢子的方向，转头不改变这一发的后续粒子。
	var side := signf(fume.body.transform.determinant())
	(fume.bullet_fx.get_parent() as Node2D).scale.x = side
	var attack := fume.attack_component
	var shot := FUME_SCENE.instantiate() as BulletLinear000Base
	shot.init_bullet({
		Bullet000Base.E_InitParasAttr.BulletLane: _plant_row(fume_pot),
		Bullet000Base.E_InitParasAttr.Position: to_local(attack.markers_2d_bullet[0].global_position),
		Bullet000Base.E_InitParasAttr.Direction: Vector2(side, 0),
	})
	shot.damage_source = Global.make_plant_damage_source(fume.plant_type)
	shot.speed *= ATTACK_SPEED_MULTIPLIER
	shot.max_distance = FUME_RANGE
	add_child(shot)
	attack.play_throw_sfx()


func _launch_pea() -> void:
	var attack := pea_shooter.attack_component
	var pea := PEA_PROJECTILE.instantiate() as BulletLinear000Base
	pea.init_bullet({
		Bullet000Base.E_InitParasAttr.BulletLane: floori((player.position.y - terrain.position.y) / TILE_SIZE.y),
		Bullet000Base.E_InitParasAttr.Position: to_local(attack.markers_2d_bullet[0].global_position),
		Bullet000Base.E_InitParasAttr.Direction: _pea_direction(),
	})
	pea.damage_source = Global.make_plant_damage_source(pea_shooter.plant_type)
	pea.speed = PROJECTILE_SPEED * ATTACK_SPEED_MULTIPLIER
	add_child(pea)
	attack.play_throw_sfx()


func _launch_projectile(attack: AttackComponentBulletBase) -> void:
	var projectile := CATTAIL_PROJECTILE.instantiate() as BulletLinear000Base
	var origin := to_local(attack.markers_2d_bullet[0].global_position)
	projectile.init_bullet({
		Bullet000Base.E_InitParasAttr.Position: origin,
		Bullet000Base.E_InitParasAttr.Direction: _cattail_direction(origin, cattail_shot_target),
	})
	projectile.damage_source = Global.make_plant_damage_source(cattail.plant_type)
	projectile.speed = PROJECTILE_SPEED * ATTACK_SPEED_MULTIPLIER
	projectile.max_distance = PROJECTILE_RANGE
	add_child(projectile)
	attack.play_throw_sfx()


func _update_selection_frame() -> void:
	selection_frame.visible = selected_actor != null
	selection_badge.visible = selection_frame.visible
	if selected_actor == null:
		return
	var cell_origin := _cell_foot_position(Vector2i.ZERO, selected_actor)
	selection_frame.position = terrain.position + selected_actor.position - cell_origin
	_update_badge_position()


func _overhead_offset(actor: Node2D) -> Vector2:
	if actor == cob:
		return Vector2(TILE_SIZE.x * 0.5, 0)
	if actor != lotus_pot:
		return Vector2.ZERO
	# 让藕花仙子的蓝条与其他植物的绿条齐平。
	return Vector2(0.0, cherry_pot.health_bar.position.y - cherry_pot.bar.position.y)


func _update_badge_position() -> void:
	var bob := BADGE_BOB_DISTANCE * selection_breath_amount
	selection_badge.position = selection_frame.position + Vector2(TILE_SIZE.x * 0.5, bob - SELECTION_BADGE_RISE) + _overhead_offset(selected_actor)


func _update_selection_breathing() -> void:
	var progress := badge_bob_elapsed / BADGE_BOB_PERIOD
	selection_breath_amount = 1.0 - absf(2.0 * progress - 1.0)
	var inset := SELECTION_CORNER_INSET - SELECTION_CORNER_SPREAD * selection_breath_amount
	selection_shadow_material.set_shader_parameter("corner_inset", inset)
	selection_frame.queue_redraw()
	lower_selection_corners.queue_redraw()
	_update_badge_position()


func _plant_grass(cell: Vector2i) -> void:
	var texture := GRASS_A if posmod(cell.x + cell.y, 2) == 0 else GRASS_B
	# The dark tile extends three source pixels below the light tile.
	var core := GRASS_CORE
	if texture == GRASS_B:
		core.position.y += 3.0
	_paint_tile(cell, texture, core)


func _paint_tile(cell: Vector2i, texture: Texture2D, core: Rect2) -> void:
	var tile := painted_tiles.get(cell) as Sprite2D
	if tile == null:
		tile = Sprite2D.new()
		tile.centered = false
		painted_tiles[cell] = tile
		var index := tile_draw_order.bsearch_custom(cell, _tile_draws_behind)
		tile_draw_order.insert(index, cell)
		terrain.add_child(tile)
		terrain.move_child(tile, index)
	tile.texture = texture
	tile.scale = Vector2(TILE_SIZE) / core.size
	tile.position = Vector2(cell * TILE_SIZE) - core.position * tile.scale


func _tile_draws_behind(a: Vector2i, b: Vector2i) -> bool:
	if a.y != b.y:
		return a.y < b.y
	return a.x > b.x


func _is_grass_cell(cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= MAP_ROWS.size():
		return false
	var row: String = MAP_ROWS[cell.y]
	return cell.x >= 0 and cell.x < row.length() and row[cell.x] == "#"


func _input(event: InputEvent) -> void:
	# 松键可能发生在界面按钮上，先于 GUI 处理，避免继续连发。
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_stop_attack_hold()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_return_to_menu()
			get_viewport().set_input_as_handled()
		elif event.ctrl_pressed and event.keycode in [KEY_0, KEY_KP_0]:
			_reset_camera()
			get_viewport().set_input_as_handled()

	if not is_camera_dragging:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		is_camera_dragging = false
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if not (event.button_mask & MOUSE_BUTTON_MASK_MIDDLE):
			is_camera_dragging = false
			return
		if not camera.top_level:
			var follow_position := camera.global_position
			camera.top_level = true
			camera.global_position = follow_position
		camera.global_position -= event.relative / camera.zoom
		_refresh_camera_view()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if touch_pad and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# 手指已经处理过，忽略同一次触摸生成的鼠标事件。
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			if selected_actor != cherry_pot:
				return
			cherry_pot.detonate()
		MOUSE_BUTTON_LEFT:
			if selected_actor in [melon_pot, lotus_pot, cannon, fume_pot, cob] and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT):
				_begin_attack_hold(event.position, true)
			else:
				_select_plant_at(event.position)
		MOUSE_BUTTON_MIDDLE:
			is_camera_dragging = true
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			var step := ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP
			var zoom_factor := camera.zoom.x / default_camera_zoom.x
			zoom_factor = clampf(zoom_factor * step, MIN_ZOOM_FACTOR, MAX_ZOOM_FACTOR)
			camera.zoom = default_camera_zoom * zoom_factor
			_refresh_camera_view()
		_:
			return
	get_viewport().set_input_as_handled()


func _follow_camera(target: Node2D) -> void:
	if camera.get_parent() == target and not camera.top_level:
		return
	is_camera_dragging = false
	if camera.get_parent() != target:
		camera.reparent(target, false)
	camera.top_level = false
	camera.position = _camera_cell_offset(target)
	_refresh_camera_view()


func _reset_camera() -> void:
	is_camera_dragging = false
	camera.top_level = false
	camera.position = _camera_cell_offset(camera.get_parent() as Node2D)
	camera.zoom = default_camera_zoom
	_refresh_camera_view()


func _refresh_camera_view() -> void:
	camera.force_update_scroll()
	_update_grid_guides()
	_update_aim_preview()


func _camera_cell_offset(actor: Node2D) -> Vector2:
	var first_cell_center := terrain.position + Vector2(TILE_SIZE) * 0.5
	return first_cell_center - _cell_foot_position(Vector2i.ZERO, actor)


# 探路与工坊共享同一份朝向、连射、装填读条和瞄准逻辑。
func _cursor_position() -> Vector2:
	if touch_pad and selected_actor != null:
		var origin := selected_actor.get_global_transform_with_canvas().origin
		return touch_pad.target(origin - Vector2(0,42))
	return get_viewport().get_mouse_position()


func _cursor_local() -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * _cursor_position()


func _aim_button_down() -> bool:
	if touch_pad:
		return touch_pad.aiming()
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)


func _update_actor_controls(delta: float) -> void:
	for plant in _preview_health:
		if is_instance_valid(plant) and is_instance_valid(_preview_health[plant]):
			_preview_health[plant].value = plant.hp_component.curr_hp
	cob_bar.visible = cherry_pot.debug_show_both_bars or not cob.is_bullet
	cob_bar.value = cob.reload_fraction()
	cannon_bar.visible = cherry_pot.debug_show_both_bars or cannon_anim.rest_left > 0.0
	cannon_bar.value = cannon_bar.max_value - cannon_anim.rest_left
	_update_grid_guides()
	_update_aim_preview()
	if selection_badge.visible:
		badge_bob_elapsed = fposmod(badge_bob_elapsed + delta, BADGE_BOB_PERIOD)
		_update_selection_breathing()
	if selected_actor == null:
		return
	if touch_pad:
		if touch_pad.aiming():
			_update_selected_facing()
			if touch_pad.mode == WalkTouch.Mode.RAPID and not is_camera_dragging:
				_touch_fire()
		return
	_update_selected_facing()
	if _attack_held:
		var cursor := _cursor_position()
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_stop_attack_hold()
		elif not is_camera_dragging and get_viewport_rect().has_point(cursor):
			_try_manual_attack(cursor, _aim_button_down())


func _process(delta: float) -> void:
	_update_actor_controls(delta)
	if selected_actor == null:
		return
	var direction := _movement_direction()
	if direction == Vector2i.ZERO:
		return
	var step: Tween = step_tweens.get(selected_actor)
	var advance := direction
	if step != null and step.is_running():
		# 两键错开按下时，给正在进行的直行补上另一轴，不重复走原来那一格。
		var current := step_directions[selected_actor]
		advance = direction - current
		if direction.x == 0 or direction.y == 0 or advance.length_squared() != 1:
			return
		step.kill()
	pot_cells[selected_actor] += advance
	step_directions[selected_actor] = direction
	step_tweens[selected_actor] = _step_to(selected_actor, pot_cells[selected_actor])



func _update_selected_facing() -> void:
	var mouse := _cursor_position()
	if get_viewport_rect().has_point(mouse):
		_face_selection_towards(mouse)


func _face_selection_towards(viewport_point: Vector2) -> void:
	if selected_actor == cob:
		return
	if selected_actor == cannon and cannon_anim.firing and cannon_anim.rest_left == 0.0:
		return
	if selected_actor == torch_pot or selected_actor == umbrella_pot or selected_actor == cherry_pot:
		return
	var local_point := selection_frame.get_global_transform_with_canvas().affine_inverse() * viewport_point
	var side := signf(local_point.x - TILE_SIZE.x * 0.5)
	if side == 0.0:
		return
	var body := plants[pots.find(selected_actor)].body
	var pose := body.transform
	if signf(pose.determinant()) != side:
		pose.x = -pose.x
		body.transform = pose


func _movement_direction() -> Vector2i:
	if touch_pad and touch_pad.direction()!=Vector2i.ZERO:
		return touch_pad.direction()
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	return Vector2i(int(right) - int(left), int(down) - int(up))


func _step_to(actor: Node2D, cell: Vector2i) -> Tween:
	var target := _cell_foot_position(cell, actor)
	# 转向时从当前实际位置续走，按剩余格距计算时长和轮子转角。
	var remaining := (target - actor.position) / Vector2(TILE_SIZE)
	var duration := STEP_TIME * remaining.length()
	var tween := create_tween()
	tween.tween_method(_move_actor.bind(actor), actor.position, target, duration)
	if is_zero_approx(remaining.x) or actor == cannon or actor == cob:
		return tween
	if actor == water_basin:
		var phase_delta := TAU * duration / BASIN_WHEEL_SWAY_PERIOD * signf(remaining.x)
		tween.parallel().tween_method(_update_basin_wheel_sway, basin_wheel_phase, basin_wheel_phase + phase_delta, duration)
	else:
		var turn := 90.0 * remaining.x
		for face_path: NodePath in [^"LeftWheel/Face", ^"RightWheel/Face"]:
			tween.parallel().tween_property(actor.get_node(face_path), "rotation_degrees", turn, duration).as_relative()
	return tween


func _move_actor(new_position: Vector2, actor: Node2D) -> void:
	actor.position = new_position
	if actor == umbrella_pot:
		umbrella_leaf.lane = _plant_row(actor)
	elif actor == cherry_pot:
		cherry_pot.row = _plant_row(actor)
	_update_plant_order()
	if actor == selected_actor:
		_update_selection_frame()


func _update_basin_wheel_sway(phase: float) -> void:
	basin_wheel_phase = fposmod(phase, TAU)
	var angle := sin(basin_wheel_phase) * BASIN_WHEEL_SWAY_DEGREES
	basin_left_wheel.rotation_degrees = angle
	basin_right_wheel.rotation_degrees = angle


func _cell_foot_position(cell: Vector2i, actor: Node2D) -> Vector2:
	var foot := terrain.position + (Vector2(cell) + Vector2(0.5, 0.75)) * Vector2(TILE_SIZE)
	if actor != water_basin:
		foot.y += FLOWER_POT_VERTICAL_OFFSET
	return foot


func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)
