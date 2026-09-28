extends Plant000Base
class_name Plant001PeaShooterSingle

@onready var attack_component: AttackComponentBulletBase = $AttackComponent


## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(attack_component.owner_update_speed)

## 施肥大招：禁用普攻+手动发射子弹，子弹0.075秒一颗，动画0.15秒一次，持续10秒
func has_ultimate() -> bool:
	return true

func _on_fertilizer_ultimate() -> void:
	var attack_comp = attack_component
	var anim_tree = attack_comp.animation_tree
	## 从根源禁用普攻
	attack_comp.disable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	## 大招期间禁用眨眼，避免动画频繁打断导致贴图错位
	blink_component.change_is_enabling(false, ComponentNormBase.E_IsEnableFactor.Attack)
	var bullet_interval: float = 0.075
	var anim_interval: float = 0.15
	var total_time: float = 3.0
	var shots: int = int(total_time / bullet_interval)
	var anim_timer: float = 0.0
	for i in range(shots):
		if not is_instance_valid(self) or not is_instance_valid(attack_comp):
			return
		## 直接发射子弹（想多快就多快，和动画无关）
		attack_comp._shoot_bullet()
		## 动画象征性抽搐（0.15秒一次，和子弹速度无关）
		anim_timer += bullet_interval
		if anim_timer >= anim_interval:
			if anim_tree != null:
				anim_tree.set(attack_comp.attack_para, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
			anim_timer = 0.0
		await get_tree().create_timer(bullet_interval).timeout
	## 恢复普攻和眨眼
	if is_instance_valid(attack_comp):
		attack_comp.enable_component(ComponentNormBase.E_IsEnableFactor.Attack)
	blink_component.change_is_enabling(true, ComponentNormBase.E_IsEnableFactor.Attack)
	_end_ultimate()
