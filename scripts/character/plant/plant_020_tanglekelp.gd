extends Plant000Base
class_name Plant020Tanglekelp

## 种在水盆上时的位置偏移（往上5像素）
const WATER_BASIN_OFFSET := Vector2(0, -5)
## 3×3范围的x方向半宽（约1.5格，格子宽约80）
const GRAB_RANGE_HALF_WIDTH := 120.0

var _is_offset_applied: bool = false
## 水盆模式下被定住的僵尸数组
var _grabbed_zombies: Array[Zombie000Base] = []
## 对应的 GrapComponent 副本数组
var _grap_components: Array[GrapComponent] = []
## 是否处于水盆定住模式（抓住僵尸后不拖下水）
var _is_grap_hold_mode: bool = false
## 是否处于水中大招期间（禁止普通攻击）
var _is_water_ultimate_active: bool = false
## 攻击组件是否因抓住僵尸而被禁用
var _attack_disabled_by_grap: bool = false

@onready var grap_component: GrapComponent = $GrapComponent
@onready var detect_component: DetectComponent = $DetectComponent
@onready var animation_tree: AnimationTree = $AnimationTree
@onready var rocks: Node2D = $GrapComponent/Rocks
@onready var detect_collision: CollisionShape2D = $DetectComponent/Area2D/CollisionShape2D

func _ready():
	super()
	# 水草粒子偏移比豌豆高一些
	ultimate_particle_y_offset = -25.0
	# 确保节点准备好后再更新一次检测范围（init_plant 在 _ready 前执行，此时 onready 变量还是 null）
	_update_detect_range()


func init_plant(plant_init_para: Dictionary) -> void:
	super(plant_init_para)
	if plant_init_para[E_PInitAttr.CharacterInitType] != E_CharacterInitType.IsNorm:
		return
	_apply_water_basin_offset()

func on_move_to_new_plant_cell(old_plant_cell: PlantCell, new_plant_cell: PlantCell):
	super(old_plant_cell, new_plant_cell)
	_apply_water_basin_offset()
	_resume_attack_if_needed()

## 被手套拿起时释放被定住的僵尸
func on_take_out_plant_cell(old_plant_cell: PlantCell):
	super(old_plant_cell)
	_release_grabbed_zombie()
	_resume_attack_if_needed()

## 如果种在水盆上则往上偏移，离开水盆则还原
func _apply_water_basin_offset():
	var should_offset := _is_in_water_basin()
	if should_offset and not _is_offset_applied:
		position += WATER_BASIN_OFFSET
		_is_offset_applied = true
	elif not should_offset and _is_offset_applied:
		position -= WATER_BASIN_OFFSET
		_is_offset_applied = false
	# 水盆里攻击范围左右各120，水里左右各75
	_update_detect_range()

## 动态切换普通攻击检测范围
func _update_detect_range():
	if detect_collision == null:
		return
	var new_shape = RectangleShape2D.new()
	if _is_in_water_basin():
		new_shape.size = Vector2(240, 5)
	else:
		new_shape.size = Vector2(150, 5)
	detect_collision.shape = new_shape

## 检测是否种在水盆上
func _is_in_water_basin() -> bool:
	# 禅境花园使用 PlantCellGarden，不会给战斗植物的 plant_cell 赋值。
	# 水盆位置和攻击范围只属于战斗格子；花园展示时应按普通状态处理。
	if not is_instance_valid(plant_cell):
		return false
	var down_plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	return is_instance_valid(down_plant) and down_plant.plant_type == Global.PlantType.P063WaterBasin

## 把原始 GrapComponent 从僵尸身上移回水草
func _return_grap_component():
	if is_instance_valid(grap_component):
		if grap_component.get_parent() != null:
			grap_component.get_parent().remove_child(grap_component)
		add_child(grap_component)
		grap_component.visible = false

## 重置抓僵尸状态（恢复动画、清理引用）
func _reset_grap_state():
	rocks.visible = false
	_grabbed_zombies.clear()
	_grap_components.clear()
	_is_grap_hold_mode = false
	animation_tree.active = true

## 重新启用攻击组件
func _resume_attack_if_needed():
	if _attack_disabled_by_grap:
		blink_component.enable_component(ComponentNormBase.E_IsEnableFactor.Attack)
		_attack_disabled_by_grap = false

## 主动释放所有被定住的僵尸（水草死亡/被拿起时调用）
func _release_grabbed_zombie():
	if _is_grap_hold_mode:
		for zombie in _grabbed_zombies:
			if is_instance_valid(zombie):
				zombie.be_free_from_grap()
		for grap in _grap_components:
			if is_instance_valid(grap):
				grap.queue_free()
		_reset_grap_state()
		_resume_attack_if_needed()
	else:
		## 普通拖下水模式：原始 GrapComponent 可能在僵尸身上，移回（水草即将销毁，无害）
		_return_grap_component()

## 抓取在延迟阶段中止（目标提前消失），没有活僵尸要释放，直接复位
func _on_grap_aborted():
	_abort_grap()

## 复位水草到可攻击状态（幂等，靠 hold 标志守卫）
func _abort_grap():
	if not _is_grap_hold_mode:
		return
	for grap in _grap_components:
		if is_instance_valid(grap):
			grap.queue_free()
	_reset_grap_state()
	_resume_attack_if_needed()

## 被定住的僵尸死亡时，从数组移除；所有僵尸死光后水草恢复自由
func _on_grabbed_zombie_death(zombie: Zombie000Base):
	if not _is_grap_hold_mode:
		return
	var idx = _grabbed_zombies.find(zombie)
	if idx < 0:
		return
	_grabbed_zombies.remove_at(idx)
	var grap = _grap_components[idx]
	_grap_components.remove_at(idx)
	if is_instance_valid(grap):
		grap.queue_free()
	if is_instance_valid(zombie):
		## 恢复行走，走两步后 is_death 自动触发倒下（detect 已禁用不会啃植物）
		zombie.force_play_death_anim()
	## 如果所有僵尸都死了，恢复攻击能力
	if _grabbed_zombies.is_empty():
		_reset_grap_state()
		_resume_attack_if_needed()

func ready_norm_signal_connect():
	super()
	detect_component.signal_can_attack.connect(start_grap_zombie)
	grap_component.signal_grap_aborted.connect(_on_grap_aborted)

## 开始攻击（主动攻击）
func start_grap_zombie():
	if _is_grap_hold_mode:
		return
	## 已经抓住/正在拖僵尸，禁止再触发（否则水中会一次秒杀多只）
	if _attack_disabled_by_grap:
		return
	# 水中大招期间禁止普通攻击
	if _is_water_ultimate_active:
		return
	## 水盆模式下已有束缚僵尸时不主动攻击
	if _is_in_water_basin() and _grabbed_zombies.size() >= 1:
		return
	grap_in_pool(detect_component.enemy_can_be_attacked)
	blink_component.disable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	_attack_disabled_by_grap = true

## 缠住僵尸
func grap_in_pool(target_zombie: Zombie000Base):
	var in_basin := _is_in_water_basin()
	## 水盆模式：只定住不拖下水
	if in_basin:
		_grab_zombie_in_basin(target_zombie)
		return
	## 普通模式：拖下水（先标伤害来源，拖下水秒杀才记到水草名下）
	grap_component.damage_source = Global.make_plant_damage_source(plant_type)
	grap_component.activate_it_to_grap_zombie(target_zombie, true)
	await get_tree().create_timer(0.3).timeout
	# 水花
	var splash: Splash = SceneRegistry.SPLASH.instantiate()
	plant_cell.add_child(splash)
	splash.global_position = global_position + Vector2(0, 10)

	var tween: Tween = create_tween()
	tween.tween_property(self, "position", position + Vector2(0, 10), 0.5)
	await tween.finished

	character_death()

## 水盆模式束缚单个僵尸（复制 GrapComponent）
func _grab_zombie_in_basin(zombie: Zombie000Base):
	if zombie == null or not is_instance_valid(zombie):
		return
	## 复制 GrapComponent
	var new_grap: GrapComponent = grap_component.duplicate()
	add_child(new_grap)
	_grap_components.append(new_grap)
	_grabbed_zombies.append(zombie)
	_is_grap_hold_mode = true
	animation_tree.active = false
	# 攻击动画带上小石子：只有僵尸脚下是陆地时才显示，水面不显示
	if zombie.curr_zombie_row_type == Global.ZombieRowType.Land:
		new_grap.get_node("Rocks").visible = true
	## 束缚僵尸（定住不拖下水）
	new_grap.activate_it_to_grap_zombie(zombie, false)
	## 监听僵尸死亡
	zombie.hp_component.signal_hp_component_death.connect(_on_grabbed_zombie_death.bind(zombie))

## 判断僵尸是否已被这株水草束缚
func _is_zombie_already_grabbed(zombie: Zombie000Base) -> bool:
	return _grabbed_zombies.has(zombie)

## 获取3×3范围内未被束缚的僵尸
func _get_zombies_in_3x3_not_grabbed() -> Array[Zombie000Base]:
	var result: Array[Zombie000Base] = []
	var kelp_row: int = plant_cell.row_col.x
	var kelp_x: float = global_position.x
	var zombie_manager = Global.main_game.zombie_manager
	for row in range(kelp_row - 1, kelp_row + 2):
		if row < 0 or row >= zombie_manager.all_zombies_2d.size():
			continue
		for zombie in zombie_manager.all_zombies_2d[row]:
			if not is_instance_valid(zombie):
				continue
			## 3×3范围：x方向±120像素（约1.5格）
			if abs(zombie.global_position.x - kelp_x) <= GRAB_RANGE_HALF_WIDTH:
				if not _is_zombie_already_grabbed(zombie):
					result.append(zombie)
	return result

## 施肥大招（仅水盆模式有效）：3×3范围束缚所有未被束缚的僵尸
## 返回 true 表示真的束缚了僵尸，false 表示范围内没有可束缚的目标
func fertilizer_ultimate() -> bool:
	if not _is_in_water_basin():
		return false
	var targets = _get_zombies_in_3x3_not_grabbed()
	if targets.is_empty():
		return false
	for zombie in targets:
		_grab_zombie_in_basin(zombie)
	return true

## 水中施肥大招：从所有水中僵尸里随机抽5个拉下水，自身不死
func water_fertilizer_ultimate() -> void:
	_is_water_ultimate_active = true
	# 收集所有脚下地形是水的僵尸
	var water_zombies: Array[Zombie000Base] = []
	var zombie_manager = Global.main_game.zombie_manager
	for row in zombie_manager.all_zombies_2d:
		for zombie in row:
			if is_instance_valid(zombie) and zombie.curr_zombie_row_type == Global.ZombieRowType.Pool:
				water_zombies.append(zombie)
	# 随机打乱，取前5个
	water_zombies.shuffle()
	var count: int = min(5, water_zombies.size())
	for i in range(count):
		var zombie = water_zombies[i]
		if not is_instance_valid(zombie):
			continue
		# 每个僵尸复制一个 GrapComponent 负责拉下水（drag_to_pool=true）
		var new_grap: GrapComponent = grap_component.duplicate()
		add_child(new_grap)
		new_grap.damage_source = Global.make_plant_damage_source(plant_type)
		new_grap.activate_it_to_grap_zombie(zombie, true)
	# 等待拉下水动画完成后结束大招锁
	await get_tree().create_timer(1.5).timeout
	_is_water_ultimate_active = false

## 水草死亡时释放僵尸
func character_death():
	## 只在水盆定住模式下释放僵尸；普通拖下水模式让 GrapComponent 留在僵尸身上完成秒杀
	if _is_grap_hold_mode:
		_release_grabbed_zombie()
	super()

## 施肥大招：水盆模式3×3束缚，水中模式随机拉5个下水
func has_ultimate() -> bool:
	return true

func _on_fertilizer_ultimate() -> void:
	if _is_in_water_basin():
		fertilizer_ultimate()
		await get_tree().create_timer(1.0).timeout
	else:
		await water_fertilizer_ultimate()
	_end_ultimate()
