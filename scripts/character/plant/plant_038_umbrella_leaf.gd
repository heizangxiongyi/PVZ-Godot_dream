extends Plant000Base
class_name Plant038UmbrellaLeaf

@onready var projectile_contact: Marker2D = $ProjectileContact
@export var is_activate_umbrella:=false
@onready var _head_shape: CollisionShape2D = $HurtBoxComponent/HurtBoxReal/CollisionShape2D
@onready var _playback: AnimationNodeStateMachinePlayback = $AnimationTree.get("parameters/StateMachine/playback")


func _ready() -> void:
	super()
	_playback.state_finished.connect(_on_umbrella_state_finished)


func _on_umbrella_state_finished(state: StringName) -> void:
	if state == &"RelayReturn" and not is_activate_umbrella:
		z_index = 0


func projectile_head_position() -> Vector2:
	var top := _head_shape.to_global(Vector2(0, _head_shape.shape.get_rect().position.y))
	top.y = minf(top.y, projectile_contact.global_position.y)
	return top

func _on_area_2d_umbrella_area_entered(area: Area2D) -> void:
	var area_owner = area.owner
	## 如果是蹦极僵尸
	if area_owner is Zombie021Bungi:
		_start_defense()
		area_owner.be_umbrella_leaf()

func _start_defense() -> void:
	is_activate_umbrella = true
	var state := _playback.get_current_node()
	if state == &"Relay" or state == &"RelayReturn":
		# 接球和防御使用同一段原动画，从当前叶片姿态接着展开。
		var clip_time := _playback.get_current_play_position()
		if state == &"RelayReturn":
			clip_time = _playback.get_current_length() - clip_time
		$AnimationTree.set("parameters/StateMachine/Umbrellaleaf_block/Seek/seek_request", clip_time)
		_playback.start(&"Umbrellaleaf_block")
	elif state == &"Umbrellaleaf_idle":
		# 同帧先接球后防御时，覆盖尚未执行的接球请求。
		if z_index == 101:
			_playback.start(&"Umbrellaleaf_block")

func activete_umbrella(for_pult := false):
	if for_pult:
		# 接球仅播放原撑伞动画的开头，再倒放同一段。连发共用当前动作。
		if not is_activate_umbrella and _playback.get_current_node() == &"Umbrellaleaf_idle":
			z_index = 101
			_playback.start(&"Relay")
		return
	_start_defense()
	z_index = 101

## 激活保护伞一次,动画调用
func activate_umbrella_once():
	is_activate_umbrella = false
	z_index = 0


