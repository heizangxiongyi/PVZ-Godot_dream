extends Plant000Base
class_name Plant068ShotgunShooter

## 散弹枪射手（P68）：先完全套用双发射手（P008）的攻击、伤害与大招，
## 美术素材走 assets/reanim/ShotgunShooter/ 里的独立副本，方便单独改图。
@onready var attack_component: AttackComponentBulletBase = $AttackComponent


## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(attack_component.owner_update_speed)

## 施肥大招：禁用普攻+手动发射子弹，子弹0.075秒一颗，动画0.15秒一次，持续3秒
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
	## 大招结束后直接手动创建一颗大豆
	_spawn_big_bullet()
	_end_ultimate()

## 手动创建一颗大豆子弹，不经过攻击组件
func _spawn_big_bullet() -> void:
	if not is_instance_valid(attack_component):
		return
	var bullets_node = attack_component.bullets
	if bullets_node == null:
		return
	## 从攻击组件获取子弹类型和发射点
	var bullet_type = attack_component.attack_bullet_type
	var marker_pos = attack_component.markers_2d_bullet[0].global_position
	var direction = attack_component.detect_component.ray_area_direction[0]
	## 实例化子弹
	var bullet = Global.get_bullet_scenes(bullet_type).instantiate()
	var bullet_paras = {
		Bullet000Base.E_InitParasAttr.IsActivateLane: attack_component.is_lane,
		Bullet000Base.E_InitParasAttr.BulletLane: lane,
		Bullet000Base.E_InitParasAttr.Position: bullets_node.to_local(marker_pos),
		Bullet000Base.E_InitParasAttr.Direction: direction,
		Bullet000Base.E_InitParasAttr.CanAttackPlantState: attack_component.can_attack_plant_status,
		Bullet000Base.E_InitParasAttr.CanAttackZombieState: attack_component.can_attack_zombie_status,
	}
	bullet.init_bullet(bullet_paras)
	bullets_node.add_child(bullet)
	bullet.damage_source = Global.make_plant_damage_source(plant_type)
	## 大豆：2倍大小，10倍伤害
	bullet.body.scale = Vector2(2, 2)
	bullet.attack_value = bullet.attack_value * 10
