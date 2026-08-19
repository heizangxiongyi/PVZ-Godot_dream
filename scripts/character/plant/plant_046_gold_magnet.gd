extends Plant000Base
class_name Plant046GoldMagnet

@onready var animation_tree: AnimationTree = $AnimationTree

@onready var marker_2d_coin: Marker2D = $Body/BodyCorrect/Marker2DCoin
var attack_cd_timer:Timer

@export var attack_cd:float = 5
## 金币吸引位置X偏移(正数=向右)
@export var coin_attract_offset_x: float = 160.0

func ready_norm():
	super()
	attack_cd_timer = Timer.new()

	attack_cd_timer.wait_time = attack_cd
	attack_cd_timer.one_shot = false
	attack_cd_timer.autostart = true
	add_child(attack_cd_timer)
	# 连接超时信号
	attack_cd_timer.timeout.connect(_on_attack_cd_timer_timeout)


## 攻击间隔后触发执行攻击
func _on_attack_cd_timer_timeout() -> void:
	# 检查场上是否有金币
	if not _has_coin_on_field():
		return
	# 播放攻击动画
	animation_tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	# 执行吸金币逻辑
	attack_once()


## 检查场上是否有金币
func _has_coin_on_field() -> bool:
	if not is_instance_valid(Global.coin_value_label):
		return false
	for c in Global.coin_value_label.get_children():
		if c is Coin:
			return true
	return false

## 吸收金币一次
func attack_once():
	if is_instance_valid(Global.coin_value_label):
		var target_pos: Vector2 = marker_2d_coin.global_position
		target_pos.x += coin_attract_offset_x
		for c in Global.coin_value_label.get_children():
			if c is Coin:
				c.be_attract_gold_magnet(target_pos)
