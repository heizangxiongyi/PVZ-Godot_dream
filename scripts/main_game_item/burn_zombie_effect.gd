extends Node2D
class_name BurnEffect

@onready var flame_neck: AnimatedSprite2D = $FlameNeck
@onready var flame_front: AnimatedSprite2D = $FlameFront
@onready var flame_heel: AnimatedSprite2D = $FlameHeel

func start_burn_effect(burn_time: float):
	flame_neck.play()
	flame_front.play()
	flame_heel.play()
	## 灼烧期间小火苗持续燃烧
	await get_tree().create_timer(burn_time, false).timeout
	queue_free()

## 终极保险：宿主血量判定死亡或宿主被删除时，立刻自我销毁
func _process(_delta: float) -> void:
	var host = get_parent()
	if not is_instance_valid(host):
		queue_free()
		return
	var hp = host.get("hp_component")
	if hp != null and hp.get("is_death"):
		queue_free()
