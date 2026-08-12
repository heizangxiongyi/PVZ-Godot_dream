extends Node2D
class_name WaterEffect

@onready var gpu_particles_2d: GPUParticles2D = $GPUParticles2D

func start_water_effect(wet_time: float):
	## 湿身期间持续滴水
	await get_tree().create_timer(wet_time, false).timeout
	gpu_particles_2d.emitting = false
	## 等最后一批水滴落地后销毁
	await get_tree().create_timer(gpu_particles_2d.lifetime + 0.2, false).timeout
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
