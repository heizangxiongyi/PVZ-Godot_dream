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

## 跟随身体贴图位置（蹦极用）：挂在外层节点画在衣服上，再每帧跟贴图
var follow_parent: Node2D
var follow_pos_target: Node2D
var follow_host: Node
var follow_pos_base := Vector2.ZERO
var follow_pos_target_popped: Node2D
var follow_pos_base_popped := Vector2.ZERO
var follow_offset := Vector2.ZERO

## 该状态为 true 时隐藏火苗（如矿工挖隧道）
var hide_var_name := &""

## 按僵尸体型微调火苗大小（默认不动，只调巨人和小鬼）
const TYPE_CONFIG := {
	Global.ZombieType.Z024Gargantuar: {"scale": 1.7},
	Global.ZombieType.Z018Digger: {"scale": 1.0, "hide_when_var": "is_dig"},
	Global.ZombieType.Z008Football: {"flame_offsets": {"neck": Vector2(0, -10), "front": Vector2(0, -10), "heel": Vector2(0, -10)}},
	Global.ZombieType.Z017Balloon: {"scale": 1.0, "parent_path": "Body/BodyCorrect", "follow_pos_path": "Body/BodyCorrect/Zombie_balloon_body1", "follow_pos_path_popped": "Body/BodyCorrect/Zombie_balloon_body2", "offset": Vector2(0, -30)},
	Global.ZombieType.Z021Bungi: {"scale": 1.0, "parent_path": "Body/BodyCorrect", "follow_pos_path": "Body/BodyCorrect/Zombie_bungi_body", "offset": Vector2(0, -30), "flame_offsets": {"neck": Vector2(-15, -15), "front": Vector2(10, -10)}},
	Global.ZombieType.Z019Pogo: {"scale": 1.0, "parent_path": "Body/BodyCorrect"},
	Global.ZombieType.Z013Zamboni: {"scale": 1.0, "offset": Vector2(70, -35)},
	Global.ZombieType.Z020Yeti: {"scale": 1.0, "offset": Vector2(0, -20)},
	Global.ZombieType.Z010Dancer: {"scale": 1.0},
	Global.ZombieType.Z025Imp: {"scale": 0.55},
}

func configure_for_zombie_type(zombie_type: Global.ZombieType) -> void:
	if not TYPE_CONFIG.has(zombie_type):
		return
	var config: Dictionary = TYPE_CONFIG[zombie_type]
	hide_var_name = config.get("hide_when_var", &"")
	## 特殊僵尸可以把火苗挂到指定身体节点（如跳跳僵尸的弹跳节点）
	if config.has("parent_path"):
		var host := get_parent()
		if host != null:
			var target := host.get_node_or_null(config["parent_path"]) as Node2D
			if target != null:
				get_parent().remove_child(self)
				target.add_child(self)
				if config.has("follow_pos_path"):
					## 挂外层保证画在衣服上面，每帧再跟随身体贴图
					follow_parent = get_parent()
					follow_pos_target = host.get_node_or_null(config["follow_pos_path"]) as Node2D
					if follow_pos_target != null and host.get("effect_follow_pos_base") is Vector2:
						follow_pos_base = host.get("effect_follow_pos_base")
					follow_host = host
					if config.has("follow_pos_path_popped"):
						follow_pos_target_popped = host.get_node_or_null(config["follow_pos_path_popped"]) as Node2D
						if follow_pos_target_popped != null and host.get("effect_follow_pos_base_popped") is Vector2:
							follow_pos_base_popped = host.get("effect_follow_pos_base_popped")
					follow_offset = config.get("offset", Vector2.ZERO)
					position = -follow_parent.position + (follow_pos_target.position - follow_pos_base) + follow_offset
				else:
					## 用弹跳节点的基准位置反推挂载偏移，把火苗锚回僵尸身体
					var base_pos := Vector2.ZERO
					if host.get("effect_follow_base_pos") is Vector2:
						base_pos = host.get("effect_follow_base_pos")
					position = -base_pos
	scale = Vector2(config.get("scale", 1.0), config.get("scale", 1.0))
	## 单独微调每朵火苗的位置（基于动画基准位置）
	if config.has("flame_offsets"):
		var flame_offsets: Dictionary = config["flame_offsets"]
		if flame_offsets.has("neck"):
			_base_pos_neck += flame_offsets["neck"]
		if flame_offsets.has("front"):
			_base_pos_front += flame_offsets["front"]
		if flame_offsets.has("heel"):
			_base_pos_heel += flame_offsets["heel"]
	## 跟随模式已经在每帧同步时带上偏移，这里不再重复加
	if not config.has("follow_pos_path"):
		position += config.get("offset", Vector2.ZERO)
	## 伴舞专属偏移：右5、上10，舞王不受影响
	if zombie_type == Global.ZombieType.Z010Dancer:
		position += Vector2(5, -10)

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
	## 指定状态为 true 时隐藏火苗（如矿工在地下挖隧道）
	if not hide_var_name.is_empty():
		visible = host.get(hide_var_name) != true
	## 跟随身体贴图的颤动
	if is_instance_valid(follow_pos_target) and is_instance_valid(follow_parent):
		var target := follow_pos_target
		var base := follow_pos_base
		## 气球破掉后切到落地身体继续跟
		if is_instance_valid(follow_pos_target_popped) and is_instance_valid(follow_host) and follow_host.get("is_pop") == true:
			target = follow_pos_target_popped
			base = follow_pos_base_popped
		position = -follow_parent.position + (target.position - base) + follow_offset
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