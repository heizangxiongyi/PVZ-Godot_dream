extends Plant000Base
class_name Plant005PotatoMine

@onready var detect_component: DetectComponent = $DetectComponent
@onready var bomb_component: BombComponentBase = $BombComponent
@onready var prepare_timer: Timer = $PrepareTimer
@onready var potato_animation_tree: AnimationTree = $AnimationTree

## 被压扁时不显示压扁贴图，直接死亡（未激活时不会爆炸，judge_death_bomb内部判断）
func be_flattened():
	if is_ultimate_invincible:
		return
	character_death_disappear()

func be_flattened_from_enemy(_character: Character000Base):
	if is_ultimate_invincible:
		return
	character_death_disappear()

## 准备时间
@export var prepare_time := 10.0

@export_group("动画状态")
@export var is_prepare_end := false


## 初始化正常出战角色
func ready_norm():
	super()
	## 土豆雷默认禁用攻击射线检测组件
	detect_component.disable_component(ComponentNormBase.E_IsEnableFactor.Prepare)
	## 默认禁用眨眼组件
	blink_component.disable_component(ComponentNormBase.E_IsEnableFactor.Prepare)

	prepare_timer.wait_time = prepare_time
	prepare_timer.start()

	if is_zombie_mode:
		prepare_timer.stop()
		_on_prepare_timer_timeout()

func ready_norm_signal_connect():
	super()
	## 准备完成后才会检测到敌人(触发爆炸\直接死亡)
	detect_component.signal_can_attack.connect(bomb_component.bomb_once)
	detect_component.signal_can_attack.connect(character_death)

	## 角色速度改变
	signal_update_speed.connect(update_prepare_speed)

## 亡语
func death_language():
	bomb_component.judge_death_bomb()

## 土豆类出土动画结束调用
func _rise_end():
	detect_component.enable_component(ComponentNormBase.E_IsEnableFactor.Prepare)
	blink_component.enable_component(ComponentNormBase.E_IsEnableFactor.Prepare)
	bomb_component.is_auto_bomb_in_death = true

## 准备时间结束
func _on_prepare_timer_timeout() -> void:
	is_prepare_end = true

## 重新设置准备时间
func set_prepare_time(new_prepare_time:float):
	prepare_time = new_prepare_time
	prepare_timer.wait_time = prepare_time
	prepare_timer.start()

## 改变准备的速度
func update_prepare_speed(speed_factor:float):
	if not prepare_timer.is_stopped():
		if speed_factor == 0:
			prepare_timer.paused = true
		else:
			prepare_timer.paused = false
			prepare_timer.start(prepare_timer.time_left / speed_factor)

## 存档土豆雷状态，搬移/读档时保留是否已出土
func gat_save_game_data_plant() -> Dictionary:
	var save_data := super()
	save_data["potato_is_prepare_end"] = is_prepare_end
	save_data["potato_prepare_time_left"] = prepare_timer.time_left if not prepare_timer.is_stopped() else 0.0
	return save_data

## 读档土豆雷状态
func load_game_data_plant(save_game_data_plant: Dictionary):
	super(save_game_data_plant)
	if bool(save_game_data_plant.get("potato_is_prepare_end", false)):
		_restore_prepare_end_state()
	else:
		var time_left: float = float(save_game_data_plant.get("potato_prepare_time_left", prepare_time))
		if time_left > 0.0:
			prepare_timer.wait_time = time_left
			prepare_timer.start(time_left)

## 恢复已出土状态，直接进入武装动画
func _restore_prepare_end_state():
	prepare_timer.stop()
	is_prepare_end = true
	_rise_end()
	var playback: AnimationNodeStateMachinePlayback = potato_animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if playback != null:
		playback.start("PotatoMine_armed")
