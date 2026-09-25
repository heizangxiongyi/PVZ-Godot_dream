extends Plant000Base
class_name Plant020Tanglekelp

## 种在水盆上时的位置偏移（往上5像素）
const WATER_BASIN_OFFSET := Vector2(0, -5)

var _is_offset_applied: bool = false
## 水盆模式下被定住的僵尸
var _grabbed_zombie: Zombie000Base = null
## 是否处于水盆定住模式（抓住僵尸后不拖下水）
var _is_grap_hold_mode: bool = false
## 攻击组件是否因抓住僵尸而被禁用
var _attack_disabled_by_grap: bool = false

@onready var grap_component: GrapComponent = $GrapComponent
@onready var detect_component: DetectComponent = $DetectComponent
@onready var animation_tree: AnimationTree = $AnimationTree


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
	var down_plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	var should_offset: bool = down_plant != null and down_plant.plant_type == Global.PlantType.P063WaterBasin
	if should_offset and not _is_offset_applied:
		position += WATER_BASIN_OFFSET
		_is_offset_applied = true
	elif not should_offset and _is_offset_applied:
		position -= WATER_BASIN_OFFSET
		_is_offset_applied = false

## 检测是否种在水盆上
func _is_in_water_basin() -> bool:
	var down_plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	return down_plant != null and down_plant.plant_type == Global.PlantType.P063WaterBasin

## 把 GrapComponent 从僵尸身上移回水草
func _return_grap_component():
	if is_instance_valid(grap_component):
		if grap_component.get_parent() != null:
			grap_component.get_parent().remove_child(grap_component)
		add_child(grap_component)
		grap_component.visible = false

## 重置抓僵尸状态（恢复动画、清理引用）
func _reset_grap_state():
	_grabbed_zombie = null
	_is_grap_hold_mode = false
	animation_tree.active = true

## 重新启用攻击组件
func _resume_attack_if_needed():
	if _attack_disabled_by_grap:
		blink_component.enable_component(ComponentNormBase.E_IsEnableFactor.Attack)
		_attack_disabled_by_grap = false

## 主动释放被定住的僵尸（水草死亡/被拿起时调用）
func _release_grabbed_zombie():
	if _is_grap_hold_mode and _grabbed_zombie != null and is_instance_valid(_grabbed_zombie):
		# 断开死亡信号
		_grabbed_zombie.hp_component.signal_hp_component_death.disconnect(_on_grabbed_zombie_death)
		_grabbed_zombie.be_free_from_grap()
	_return_grap_component()
	_reset_grap_state()

## 被定住的僵尸死亡时，水草恢复自由，僵尸正常倒下
func _on_grabbed_zombie_death():
	if _grabbed_zombie != null and is_instance_valid(_grabbed_zombie):
		_grabbed_zombie.hp_component.signal_hp_component_death.disconnect(_on_grabbed_zombie_death)
	# 先把 GrapComponent 移回水草，避免僵尸死亡时被一起释放
	_return_grap_component()
	if _grabbed_zombie != null and is_instance_valid(_grabbed_zombie):
		# 恢复动画组件
		_grabbed_zombie.anim_component.resume_anim()
		# 再调用一次 character_death 确保 is_death=true 并触发 AnimationTree 状态切换到死亡动画
		# 保持 move_component 的 IsDeath=true（停止移动），避免僵尸死亡后还走动
		_grabbed_zombie.character_death()
	_reset_grap_state()
	_resume_attack_if_needed()

func ready_norm_signal_connect():
	super()
	detect_component.signal_can_attack.connect(start_grap_zombie)

## 开始攻击
func start_grap_zombie():
	if _is_grap_hold_mode:
		return
	grap_in_pool(detect_component.enemy_can_be_attacked)
	blink_component.disable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	_attack_disabled_by_grap = true

## 缠住僵尸
func grap_in_pool(target_zombie:Zombie000Base):
	var in_basin := _is_in_water_basin()
	## 水盆模式：只定住不拖下水
	if in_basin:
		grap_component.activate_it_to_grap_zombie(target_zombie, false)
		_grabbed_zombie = target_zombie
		_is_grap_hold_mode = true
		animation_tree.active = false
		# 监听僵尸死亡，僵尸死后水草恢复
		_grabbed_zombie.hp_component.signal_hp_component_death.connect(_on_grabbed_zombie_death)
		return
	## 普通模式：拖下水
	grap_component.activate_it_to_grap_zombie(target_zombie, true)
	await get_tree().create_timer(0.3).timeout
	# 水花
	var splash:Splash = SceneRegistry.SPLASH.instantiate()
	plant_cell.add_child(splash)
	splash.global_position = global_position + Vector2(0, 10)

	var tween:Tween = create_tween()
	tween.tween_property(self, "position", position + Vector2(0, 10), 0.5)
	await tween.finished

	character_death()

## 水草死亡时释放僵尸
func character_death():
	_release_grabbed_zombie()
	super()
