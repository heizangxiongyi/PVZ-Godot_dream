extends Node2D
class_name GrapComponent

## 抓取在延迟阶段中止（目标提前消失），通知水草复位
signal signal_grap_aborted

## 伤害来源：拖下水秒杀时标到关卡结束的伤害统计里。由植物在调用 activate 前写入
var damage_source: StringName = &""

@onready var anim_tanglekelp_grab: AnimationPlayer = $Anim_Tanglekelp_grab

func activate_it_to_grap_zombie(zombie:Zombie000Base, drag_to_pool:bool = true):
	## 由僵尸自己决定抓取前需要等待稳定的帧数（落地/掉落动画归位）
	var delay_frames:int = zombie.get_grap_delay_frames()
	for i in range(delay_frames):
		await get_tree().process_frame
	var delay_time:float = zombie.get_grap_delay_time()
	if delay_time > 0.0:
		await get_tree().create_timer(delay_time).timeout
	## 延迟期间目标已消失，中止抓取（保持附着在水草身上）
	if not is_instance_valid(zombie):
		signal_grap_aborted.emit()
		return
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
		## 标上伤害来源（拖下水 = 秒杀，走 Hp_loss_death → Hp_loss → 结算面板记账）
		var prev_source: StringName = &""
		if damage_source != &"":
			prev_source = Global.push_damage_source(damage_source)
		## 拖下水 = 秒杀，走 Hp_loss_death → Hp_loss → 结算面板记账。
		## 第二个 true = 秒杀类：统计面板记飘字那个数，不是真实掉血。
		## 这里直接调 hp_component 而不是 character_death_not_disappear()，
		## 因为后者被很多僵尸重写成了无参版本，加不了参数。
		zombie.hp_component.Hp_loss_death(false, true)
		if damage_source != &"":
			Global.pop_damage_source(prev_source)
		## 水花
		var splash:Splash = SceneRegistry.SPLASH.instantiate()
		zombie.add_child(splash)
		splash.global_position = global_position
		splash.z_index += 5

		var tween:Tween = create_tween()
		tween.tween_property(zombie.body, "position", zombie.body.position + Vector2(0, 100), 1)
		await tween.finished

		zombie.queue_free()
	## drag_to_pool=false 时保持附着在僵尸身上，僵尸被定住
