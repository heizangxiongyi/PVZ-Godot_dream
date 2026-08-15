extends Node2D
class_name BurnEffect

@onready var flame_neck: AnimatedSprite2D = $FlameNeck
@onready var flame_front: AnimatedSprite2D = $FlameFront
@onready var flame_heel: AnimatedSprite2D = $FlameHeel

var _base_pos_neck: Vector2
var _base_pos_front: Vector2
var _base_pos_heel: Vector2
var _base_scale_neck: float
var _base_scale_front: float
var _base_scale_heel: float
var _t := 0.0

## 按僵尸体型微调火苗大小（默认不动，只调巨人和小鬼）
const TYPE_CONFIG := {
	Global.ZombieType.Z024Gargantuar: {"scale": 1.7},
	Global.ZombieType.Z019Pogo: {"scale": 1.0, "parent_path": "Body/BodyCorrect"},
	Global.ZombieType.Z013Zamboni: {"scale": 1.0, "offset": Vector2(70, -35)},
	Global.ZombieType.Z020Yeti: {"scale": 1.0, "offset": Vector2(0, -20)},
	Global.ZombieType.Z025Imp: {"scale": 0.55},
}

func configure_for_zombie_type(zombie_type: Global.ZombieType) -> void:
	if not TYPE_CONFIG.has(zombie_type):
		return
	var config: Dictionary = TYPE_CONFIG[zombie_type]
	## 特殊僵尸可以把火苗挂到指定身体节点（如跳跳僵尸的弹跳节点）
	if config.has("parent_path"):
		var host := get_parent()
		if host != null:
			var target := host.get_node_or_null(config["parent_path"]) as Node2D
			if target != null:
				var keep_pos := global_position
				get_parent().remove_child(self)
				target.add_child(self)
				global_position = keep_pos
	scale = Vector2(config.get("scale", 1.0), config.get("scale", 1.0))
	position += config.get("offset", Vector2.ZERO)

func _ready():
	_base_pos_neck = flame_neck.position
	_base_pos_front = flame_front.position
	_base_pos_heel = flame_heel.position
	_base_scale_neck = flame_neck.scale.x
	_base_scale_front = flame_front.scale.x
	_base_scale_heel = flame_heel.scale.x

func start_burn_effect(burn_time: float):
	flame_neck.play()
	flame_front.play()
	flame_heel.play()
	## 灼烧期间小火苗持续燃烧
	await get_tree().create_timer(burn_time, false).timeout
	queue_free()

## 终极保险：宿主血量判定死亡或宿主被删除时，立刻自我销毁
func _process(delta: float) -> void:
	var host = get_parent()
	if not is_instance_valid(host):
		queue_free()
		return
	var hp = host.get("hp_component")
	if hp != null and hp.get("is_death"):
		queue_free()
		return
	_t += delta
	_update_flicker(flame_neck, _base_pos_neck, _base_scale_neck, 0.0)
	_update_flicker(flame_front, _base_pos_front, _base_scale_front, 2.1)
	_update_flicker(flame_heel, _base_pos_heel, _base_scale_heel, 4.2)

## 每朵火苗独立抖动：位置浮动 + 缩放呼吸 + 轻微摆动
func _update_flicker(flame: AnimatedSprite2D, base_pos: Vector2, base_scale: float, phase: float):
	flame.position = base_pos + Vector2(
		sin(_t * 8.0 + phase) * 1.2,
		sin(_t * 11.0 + phase * 1.7) * 1.6
	)
	flame.scale = Vector2.ONE * base_scale * (1.0 + sin(_t * 7.0 + phase * 2.3) * 0.08)
	flame.rotation = sin(_t * 6.0 + phase * 0.9) * 0.06
