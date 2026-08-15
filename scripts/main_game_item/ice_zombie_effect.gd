extends Node2D
class_name IceEffect

@onready var icetrap: Sprite2D = $Icetrap
@onready var icetrap_2: Sprite2D = $Icetrap2
@onready var gpu_particles_2d: GPUParticles2D = $GPUParticles2D

func _ready() -> void:
	## 把背面冰壳挂到僵尸身体下并画在身体后面，做出“包住”效果且不沉进草坪
	var host := get_parent()
	if host == null:
		return
	var body_node := host.get("body") as Node2D
	if body_node == null:
		return
	var keep_pos := icetrap_2.global_position
	if icetrap_2.get_parent() != null:
		icetrap_2.get_parent().remove_child(icetrap_2)
	body_node.add_child(icetrap_2)
	icetrap_2.global_position = keep_pos
	icetrap_2.z_index = 0
	icetrap_2.show_behind_parent = true

func start_ice_effect(ice_time:float):
	await get_tree().create_timer(ice_time, false).timeout
	icetrap.visible = false
	icetrap_2.visible = false

	gpu_particles_2d.emitting = true

	await gpu_particles_2d.finished
	queue_free()

