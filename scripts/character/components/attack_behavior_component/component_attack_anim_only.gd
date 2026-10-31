extends AttackComponentBase
class_name AttackComponentAnimOnly
## 只播攻击动画、不发射子弹的攻击组件
##
## 给「整帧序列 + AnimatedSprite2D」的植物用。投手那套 AttackComponentBulletPultBase
## 里写死了 `../AnimationTree` 和 `parameters/OneShot/request`，帧图没有 AnimationTree，
## 直接用会报错。本组件把「触发攻击」改成发信号，由植物自己 `play()` 攻击动画，
## 播完靠 `animation_finished` 回到待机。
##
## 场景结构（照抄 plant_040_melon_pult 的检测部分）：
##   AttackComponent (Node2D, 本脚本)
##     AttackCdTimer (Timer)
##     DetectComponent (Node2D, component_detect.gd)
##       Area2D (position (0,-25), collision_layer 0)
##         CollisionShape2D (position (500,0), RectangleShape2D 1000x5)

## 该播攻击动画了（植物连这个信号）
signal signal_attack_anim

## 冷却计时器
@onready var attack_cd_timer: Timer = $AttackCdTimer

## 两次攻击的间隔（秒）
@export var attack_cd: float = 3.0


func _ready() -> void:
	super()
	attack_cd_timer.wait_time = attack_cd
	## 场景里没连信号时自己连上，免得忘记配 connection
	if not attack_cd_timer.timeout.is_connected(_on_attack_cd_timer_timeout):
		attack_cd_timer.timeout.connect(_on_attack_cd_timer_timeout)


## 开始攻击（检测到敌人时由 AttackComponentBase.update_is_attack_factors 调用）
func attack_start():
	if not is_inside_tree():
		return
	super()
	## 手套刚把这个植物放下：冷却接着上次的进度走，不重新抽首发等待
	if consume_carry_cd():
		return
	## 首次出手前随机等一段（原版：0 ~ 一个完整基准间隔），避免同屏植物齐射
	## process_always 传 false：软暂停时这个等待也跟着停
	await get_tree().create_timer(get_first_attack_delay(), false).timeout
	if not is_inside_tree():
		return
	if is_attack_res:
		## 首次进入攻击不额外等冷却，先打一发再进循环（timeout 回调里会自己 start）
		if attack_cd_timer.is_stopped():
			_on_attack_cd_timer_timeout()
	else:
		attack_end()


## 结束攻击（敌人离开检测区）
func attack_end():
	super()
	attack_cd_timer.stop()


## 冷却到点：前方有敌人就播一次攻击动画
func _on_attack_cd_timer_timeout() -> void:
	## 原版规则：这一发之后重新抽一个间隔（见 AttackComponentBase.calc_attack_cd_wait_time）
	attack_cd_timer.start(calc_attack_cd_wait_time())
	if not is_instance_valid(detect_component):
		return
	var enemy := detect_component.update_first_enemy()
	if is_instance_valid(enemy):
		signal_attack_anim.emit()


## 速度变化（冰冻减速 / 暂停等），冷却跟着缩放
func owner_update_speed(speed_product: float):
	if speed_product <= 0.0:
		## 速度归零：冻住时冷却也停住，解冻后按剩余时间接着走
		if not attack_cd_timer.is_stopped():
			attack_cd_timer.paused = true
		return
	if not attack_cd_timer.is_stopped():
		attack_cd_timer.paused = false
		## 剩余时间只按「其它因子」缩放；种下时的 ±10% 终身因子不参与冷却
		attack_cd_timer.start(attack_cd_timer.time_left / get_attack_cd_speed_product())
	attack_cd_timer.wait_time = calc_attack_cd_wait_time()
