extends Node2D
class_name GrapComponent

@onready var anim_tanglekelp_grab: AnimationPlayer = $Anim_Tanglekelp_grab

func activate_it_to_grap_zombie(zombie:Zombie000Base, drag_to_pool:bool = true):
	## 等待2帧，让目标落地动画（影子等节点）完全归位，避免定住时冻结在偏移位置
	await get_tree().process_frame
	await get_tree().process_frame
	get_parent().remove_child(self)
	zombie.body.add_child(self)
	visible = true
	## 如果在潜水
	if zombie.curr_be_attack_status == Zombie000Base.E_BeAttackStatusZombie.IsDownPool:
		global_position = zombie.shadow.global_position + Vector2(0, 30)
	else:
		global_position = zombie.shadow.global_position + Vector2(0, 0)

	await zombie.be_grap_in_pool()
	anim_tanglekelp_grab.play("Tanglekelp_grab")
	await anim_tanglekelp_grab.animation_finished
	if drag_to_pool:
		zombie.character_death_not_disappear()
		## 水花
		var splash:Splash = SceneRegistry.SPLASH.instantiate()
		zombie.add_child(splash)
		splash.global_position = global_position
		splash.z_index += 5

		var tween:Tween = create_tween()
		tween.tween_property(zombie.body, "position", zombie.body.position + Vector2(0, 100), 1)
		tween.tween_property(zombie.body, "position", zombie.body.position + Vector2(0, 100), 0.5)
		await tween.finished

		zombie.queue_free()
	## drag_to_pool=false 时保持附着在僵尸身上，僵尸被定住
