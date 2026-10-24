extends ComponentNormBase
class_name SleepComponent


@onready var anim_sleep: AnimationPlayer = $AnimSleep

## 是否正在睡觉
var is_sleeping:bool = false
## 是否被咖啡豆唤醒过：一旦唤醒，白天也不能再被 judge_is_sleeping 判回睡觉
var is_woken_by_coffee:bool = false

signal signal_is_sleep
signal signal_not_is_sleep

## 睡眠影响的节点,在植物本体中调用judge_is_sleeping()使对应节点disable
@export var sleep_influence_components:Array[ComponentNormBase]

## 植物本体_ready节点调用
func judge_is_sleeping() -> void:
	## 被咖啡豆唤醒过的蘑菇，任何重新判定（手套搬移/昼夜切换）都保持醒着
	if is_woken_by_coffee:
		end_sleep()
		return
	var curr_root = get_tree().current_scene
	## 如果是主游戏根节点
	if curr_root is MainGameManager:
		## 用运行时昼夜状态_is_night判断，不读全局game_para.is_day（F1切换不修改关卡原始数据）
		if not curr_root._is_night:
			start_sleep()
		else:
			end_sleep()
	## 如果是花园场景
	elif curr_root is GardenManager:
		if curr_root.curr_bg_type == GardenManager.E_GardenBgType.GreenHouse:
			start_sleep()
		else:
			end_sleep()


func start_sleep():
	visible = true
	anim_sleep.play("zzz")
	signal_is_sleep.emit()


func end_sleep():
	visible = false
	anim_sleep.stop()
	signal_not_is_sleep.emit()


## 咖啡豆唤醒：除了结束睡眠，还要打上持久标记，之后 judge_is_sleeping 不再让它睡回去
func wake_up_by_coffee():
	is_woken_by_coffee = true
	end_sleep()

## 更新动画速度
func owner_update_speed(speed_product:float):
	anim_sleep.speed_scale = speed_product


