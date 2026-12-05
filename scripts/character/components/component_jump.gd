extends ComponentNormBase
## 跳跃组件
class_name JumpComponent

@onready var owner_zombie: Zombie000Base = owner
@onready var move_component: MoveComponent = %MoveComponent
@onready var detect_component: DetectComponent = %DetectComponent

## 影子定位僵尸本体位置
@onready var shadow: Sprite2D = %Shadow

## 跳跃距离，跳跃完成后移动本体节点的距离
@export var jump_x :float= 150
## 可以跳跃的敌人状态
@export_flags("1 正常", "2 悬浮", "4 地刺", "8 低矮") var can_attack_plant_status:int = 9
@export_flags("1 正常", "2 跳跃", "4 水下", "8 空中", "16 地下")var can_attack_zombie_status:int = 1
## 跳跃补偿(只对植物生效)，是否跳跃过程中向后滑步保障不越过植物过多
@export var is_jump_compensate_plant := true
var is_jump_compensate = false
## 跳跃补偿距离
@export var jump_compensate_distance: float = 40	# 跳过植物的距离
var jump_plant_position_x : float# 正在跳跃的植物的X值

## 跳跃被高坚果强行停止
var is_jump_stop := false
## 跳跃高坚果位置
var jump_stop_postion :Vector2
## 跳跃中
var is_jumping := false
## 屋顶跳跃期间，按照动画中影子的实际横坐标持续贴合坡面。
## 这样落地帧本身就在正确高度，不会落地后再突然纠正位置。
var _jump_slope: MainGameSlope
var _jump_last_slope_y := 0.0
var _is_following_jump_slope := false
@export_group("跳跃音效")
@export var jump_sfx:StringName

## 外部需要的组件（攻击行为组件）连接该信号
## 检测到可攻击敌人，开始跳跃信号
signal signal_jump_start()
signal signal_jump_end()
## 跳跃结束后摇结束
signal signal_jump_end_end()

## 我是僵尸模式检测脑子
signal signal_detect_brain()

@warning_ignore("unused_parameter")
func _process(delta: float) -> void:
	if is_jump_compensate and is_jumping:
		if shadow.global_position.x < jump_plant_position_x - jump_compensate_distance:
			var diff = shadow.global_position.x - (jump_plant_position_x - jump_compensate_distance)
			owner_zombie.global_position.x -= diff
	_update_jump_slope_follow()


## 启用组件
func enable_component(is_enable_factor:E_IsEnableFactor):
	super(is_enable_factor)
	for node in get_children():
		if node is Area2D:
			var area_2d = node as Area2D
			area_2d.monitoring = true
			# 启用后立即检查当前区域内的重叠对象
			for overlap_area in area_2d.get_overlapping_areas():
				_on_area_2d_area_entered(overlap_area)


## 禁用组件
func disable_component(is_enable_factor:E_IsEnableFactor):
	super(is_enable_factor)
	for node in get_children():
		if node is Area2D:
			var area_2d = node as Area2D
			area_2d.monitoring = false

## 开始跳跃
## [is_jump_compensate:bool]是否有跳跃补偿
## [global_pos_x:float]跳跃补偿对应植物位置
func jump_start(curr_is_jump_compensate:bool, global_pos_x:float=0):
	self.is_jump_compensate = curr_is_jump_compensate
	is_jumping = true
	_begin_jump_slope_follow()
	signal_jump_start.emit()
	if self.is_jump_compensate:
		jump_plant_position_x = global_pos_x

## 结束跳跃，动画调用
func jump_end():
	# 动画方法轨在落地帧调用这里；先采样最终影子位置，确保落点高度一次到位。
	_update_jump_slope_follow()
	is_jumping = false
	signal_jump_end.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	if owner_zombie.is_mini_zombie:
		jump_x /= 2
	_move_owner_to_x_with_slope(owner_zombie.global_position.x - jump_x)
	signal_jump_end_end.emit()
	#print("跳跃结束修改完成位置")

## 跳跃被高坚果强行停止
func jump_be_stop(plant:Plant000Base):
	is_jump_stop = true
	jump_stop_postion = plant.global_position

## 动画调用，判断跳跃是否被强行停止
func judge_jump_be_stop():
	if is_jump_stop:
		await jump_end()
		_move_owner_to_x_with_slope(jump_stop_postion.x + 20)


## 跳跃直接修改横坐标，不会经过 MoveComponent 的逐帧斜坡修正。
## 用起点与实际落点的屋顶高度差同步修正纵坐标，使落地后继续贴着坡面行走。
func _move_owner_to_x_with_slope(target_global_x: float) -> void:
	var slope: MainGameSlope = null
	if is_instance_valid(Global.main_game):
		slope = Global.main_game.main_game_slope
	var old_slope_y := 0.0
	if is_instance_valid(slope):
		if _is_following_jump_slope and slope == _jump_slope:
			old_slope_y = _jump_last_slope_y
		else:
			old_slope_y = slope.get_all_slope_y(owner_zombie.global_position.x)
	owner_zombie.global_position.x = target_global_x
	if is_instance_valid(slope):
		var new_slope_y := slope.get_all_slope_y(target_global_x)
		owner_zombie.move_y_zombie(new_slope_y - old_slope_y)
	_is_following_jump_slope = false
	_jump_slope = null


func _begin_jump_slope_follow() -> void:
	_is_following_jump_slope = false
	_jump_slope = null
	if not is_instance_valid(Global.main_game):
		return
	_jump_slope = Global.main_game.main_game_slope
	if not is_instance_valid(_jump_slope):
		_jump_slope = null
		return
	_jump_last_slope_y = _jump_slope.get_all_slope_y(shadow.global_position.x)
	_is_following_jump_slope = true


func _update_jump_slope_follow() -> void:
	if not is_jumping or not _is_following_jump_slope or not is_instance_valid(_jump_slope):
		return
	var visual_slope_y := _jump_slope.get_all_slope_y(shadow.global_position.x)
	var slope_delta := visual_slope_y - _jump_last_slope_y
	if not is_zero_approx(slope_delta):
		owner_zombie.move_y_zombie(slope_delta)
	_jump_last_slope_y = visual_slope_y

## 射线检测区域
func _on_area_2d_area_entered(area: Area2D) -> void:
	var enemy = area.owner
	if enemy is Plant000Base:
		var enemy_plant:Plant000Base = enemy
		## 如果当前植物可以被僵尸攻击到
		if enemy_plant.curr_be_attack_status & can_attack_plant_status:
			jump_start(is_jump_compensate_plant, enemy.global_position.x)

	#plant.be_zombie_eat(20)
	elif enemy is Zombie000Base:
		var enemy_zombie:Zombie000Base = enemy
		## 连接信号僵尸状态变化函数
		enemy_zombie.signal_status_update.connect(_on_enemy_zombie_status_change.bind(enemy_zombie))

		## 如果当前僵尸可以被僵尸攻击到
		if enemy_zombie.curr_be_attack_status & can_attack_zombie_status:
			## 跳过僵尸时没有补偿
			is_jump_compensate = false
			jump_start(false)

	## 保龄球子弹
	elif enemy is Bullet000Base:
		is_jump_compensate = false
		jump_start(false)

## 敌人离开当前射线检测区域
func _on_area_2d_area_exited(area: Area2D) -> void:
	var enemy = area.owner
	## 断开僵尸的状态变换信号
	if enemy is Zombie000Base:
		var enemy_zombie:Zombie000Base = enemy
		## 连接信号僵尸状态变化函数
		enemy_zombie.signal_status_update.disconnect(_on_enemy_zombie_status_change.bind(enemy_zombie))


## 僵尸敌人状态变化时函数，与状态变化信号连接
func _on_enemy_zombie_status_change(zombie:Zombie000Base):
	## 如果当前僵尸敌人可以被攻击
	if zombie.curr_be_attack_status & can_attack_plant_status:
		jump_start(false)

func _play_jump_SFX():
	SoundManager.play_character_SFX(jump_sfx)


func _on_area_2d_brain_area_entered(area: Area2D) -> void:
	## 我是僵尸模式的脑子
	if area.owner is BrainOnZombieMode:
		signal_detect_brain.emit()
