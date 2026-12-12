extends AttackComponentAnimOnly
class_name AttackComponentPultAnim

## 投手类：整帧攻击动画 + 抛物线子弹
##
## 在 AttackComponentAnimOnly 的基础上补上「发射子弹」。
## 原版投手组件 AttackComponentBulletPultBase 写死了 `../AnimationTree` 和
## `parameters/OneShot/request`，整帧序列的植物没有 AnimationTree，用不了。
##
## 分工：
##   本组件 —— 冷却到点、找目标、发 signal_attack_anim（植物播动画）、缓存目标
##   植物   —— 收到信号播攻击动画，播到出手帧时回头调 shoot_bullet()
##
## 场景结构（照抄 plant_040_melon_pult 的检测部分）：
##   AttackComponent (Node2D, 本脚本)
##     AttackCdTimer (Timer)
##     DetectComponent (Node2D, component_detect.gd)
##       Area2D (position (0,-25), collision_layer 0)
##         CollisionShape2D (position (500,0), RectangleShape2D 1000x5)

## 子弹类型
@export var attack_bullet_type: Global.BulletType = Global.BulletType.Bullet020LotusOrb
## 子弹生成本地位置（世界像素，相对植物根节点）
@export var markers_2d_bullet: Array[Marker2D]
## 出手音效
@export var attack_sfx: StringName = &"Throw"

## 冷却到点那一刻锁定的目标，抛物线要用它的位置当落点
var last_target_enemy: Character000Base
var last_target_enemy_global_pos: Vector2

## 主游戏场景子弹父节点
var bullets: Node2D


func _ready() -> void:
	super()
	if is_instance_valid(Global.main_game):
		bullets = Global.main_game.bullets


## 冷却到点：锁定目标并发信号让植物播动画
func _on_attack_cd_timer_timeout() -> void:
	## 原版规则：这一发之后重新抽一个间隔（见 AttackComponentBase.calc_attack_cd_wait_time）
	attack_cd_timer.start(calc_attack_cd_wait_time())
	if not is_instance_valid(detect_component):
		return
	var enemy := detect_component.update_first_enemy()
	if not is_instance_valid(enemy):
		return
	last_target_enemy = enemy
	## 与西瓜投手一致：瞄受击框、且再往上抬 20 像素（打身体而不是脚）
	last_target_enemy_global_pos = enemy.hurt_box_component.global_position + Vector2(0, -20)
	signal_attack_anim.emit()


## 由植物在攻击动画的出手帧调用，抛出子弹
func shoot_bullet() -> void:
	if markers_2d_bullet.is_empty():
		return
	if not is_instance_valid(bullets) and is_instance_valid(Global.main_game):
		bullets = Global.main_game.bullets
	if not is_instance_valid(bullets):
		return
	var scene: PackedScene = Global.get_bullet_scenes(attack_bullet_type)
	if scene == null:
		return
	var plant := owner as Plant000Base

	for i in markers_2d_bullet.size():
		var marker: Marker2D = markers_2d_bullet[i]
		if not is_instance_valid(marker):
			continue
		var bullet: Bullet000Base = scene.instantiate()
		if bullet == null:
			continue
		## 朝向：有检测射线就顺着射线，否则默认向右
		var direction := Vector2.RIGHT
		if is_instance_valid(detect_component) and i < detect_component.ray_area_direction.size():
			direction = detect_component.ray_area_direction[i]

		var paras: Dictionary[Bullet000Base.E_InitParasAttr, Variant] = {
			Bullet000Base.E_InitParasAttr.IsActivateLane: true,
			Bullet000Base.E_InitParasAttr.BulletLane: plant.lane if plant != null else -1,
			Bullet000Base.E_InitParasAttr.Position: bullets.to_local(marker.global_position),
			Bullet000Base.E_InitParasAttr.Direction: direction,
			Bullet000Base.E_InitParasAttr.CanAttackPlantState: 1,
			Bullet000Base.E_InitParasAttr.CanAttackZombieState: 5,
			## 锁目标到现在隔了出手帧（约 0.4s），目标可能已被打死释放，
			## 已释放对象不能进子弹参数，退化成 null，落点仍用下面记下的位置
			Bullet000Base.E_InitParasAttr.Enemy: last_target_enemy if is_instance_valid(last_target_enemy) else null,
			Bullet000Base.E_InitParasAttr.EnemyGloPos: last_target_enemy_global_pos,
		}
		if plant != null and not plant.is_hypno:
			paras[Bullet000Base.E_InitParasAttr.PultSourceX] = plant.global_position.x
		bullet.init_bullet(paras)
		## 关卡结束的伤害统计要认这颗子弹是谁打的
		if plant != null:
			bullet.damage_source = Global.make_plant_damage_source(plant.plant_type)
		bullets.add_child(bullet)

	play_throw_sfx()


func play_throw_sfx() -> void:
	SoundManager.play_character_SFX(attack_sfx)
