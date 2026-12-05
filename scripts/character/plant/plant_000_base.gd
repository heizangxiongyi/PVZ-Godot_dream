extends Character000Base
class_name Plant000Base

@onready var sleep_component: SleepComponent = %SleepComponent
@onready var blink_component: BlinkComponent = %BlinkComponent
## 花园组件
@onready var garden_component: GardenComponent = %GardenComponent

#region 植物类基础属性

@export var plant_type:Global.PlantType
## 植物初始化受击状态（从1[is_norm] 开始）僵尸攻击检测时判断是否可以攻击
@export var init_be_attack_status :E_BeAttackStatusPlant = E_BeAttackStatusPlant.IsNorm
## 是否白天睡觉
@export var is_sleep_in_day:bool = false
## 植物是否可以挂载梯子(Nrom位置植物使用)
@export var is_can_ladder := false
## 植物当前状态，僵尸攻击检测时判断是否可以攻击
var curr_be_attack_status:E_BeAttackStatusPlant = E_BeAttackStatusPlant.IsNorm
## 行和列
var row_col:Vector2i = Vector2i(-1, -1)
## 植物所在格子
var plant_cell:PlantCell
## 植物死亡后是否直接删除
var is_death_free:= true
## 是否为模仿者材质
var is_imitater_material:=false

## 植物被手套搬到新格子后调用，子类可重连绑定旧格子的信号
func on_move_to_new_plant_cell(_old_plant_cell: PlantCell, _new_plant_cell: PlantCell):
	pass

func on_take_out_plant_cell(_plant_cell: PlantCell):
	pass
#endregion

#region 植物动画
@export_group("动画状态")
@export var is_sleeping:=false
## 是否正在被咖啡豆唤醒中
var is_being_woken_up:bool = false
## 是否被模仿者锁定（不可搬运/铲除）
var is_locked_by_imitater := false
## 施肥大招期间无敌（不掉血、不被秒杀）
var is_ultimate_invincible := false
## 是否在花园水族馆
@export var is_garden_aquarium := false

## 植物梯子状态变化信号
@warning_ignore("unused_signal")
signal signal_ladder_update

#region 角色枚举
## 检测攻击时，根据状态判断是否可以攻击
enum E_BeAttackStatusPlant{
	IsNorm = 1,		## 正常
	IsFloat = 2,	## 悬浮
	IsDown = 4, 	## 地刺
	IsShort = 8,	## 低矮

}
#endregion


#region 花园植物
## 花园初始化数据
var garden_date_init:Dictionary
#endregion


#region 初始化相关
func _ready() -> void:
	super()
	if is_imitater_material:
		plant_imitater_update_body()

	if plant_type == 0:
		push_error(name, "植物类型未赋值")

	## ── 软暂停（左下角暂停按钮）───────────────
	## 植物是 PlantCell 的子节点，而格子为了暂停时还能点，被设成了 PROCESS_MODE_ALWAYS。
	## 这里显式设回 PAUSABLE，让攻击、计时器、休眠、眨眼这些真正"游戏逻辑"跟着暂停一起停。
	## Body 单独设 ALWAYS：一是暂停时植物还能轻微摇摆（画面不至于死板），
	## 二是大招/叶绿素那些 create_tween 的目标节点要能跑，否则 tween 会卡住不结束。
	## AnimComponent 保持冻结（状态机不切攻击），只有施肥大招期间才临时解冻。
	## 未暂停时 PAUSABLE 与默认的 INHERIT 行为完全一致，平时没有副作用。
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if is_instance_valid(body):
		body.process_mode = Node.PROCESS_MODE_ALWAYS
	## 但 Body 底下有些节点是**独立逐帧播放**的，并不受 AnimationTree 管控：
	## 火焰豌豆的火苗（Body/BodyCorrect/Anim_stem/FirePea_flame2）、
	## 火焰西瓜的火（Body/BodyCorrect/BasketMove/Fire）都是 AnimatedSprite2D + autoplay，
	## 挂在 ALWAYS 下面就会在暂停里一直跳。这类纯装饰精灵收回 PAUSABLE。
	for sprite in body.find_children("*", "AnimatedSprite2D", true, false):
		sprite.process_mode = Node.PROCESS_MODE_PAUSABLE
	## 同理的还有 Body 下的粒子：墓碑吞噬者啃墓碑的石屑
	## （Body/BodyCorrect/GPUParticles2DGraveBuster）会在暂停里继续喷。
	## 注意大招粒子是运行时挂在 get_parent() 下并显式设 ALWAYS 的，不受这里影响。
	for particle_node in body.find_children("*", "GPUParticles2D", true, false):
		particle_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	for particle_node in body.find_children("*", "CPUParticles2D", true, false):
		particle_node.process_mode = Node.PROCESS_MODE_PAUSABLE

## 植物初始化属性
enum E_PInitAttr{
	CharacterInitType,	## 角色初始化类型（正常、展示、花园）
	PlantCell,			## 植物格子
	IsImitaterMaterial,	## 是否为模仿者材质
	GardenDate,			## 花园数据
	IsZombieMode,			## 我是僵尸模式
}
## 植物初始化相关, 创建植物时 加入场景树之前赋值
func init_plant(plant_init_para:Dictionary):
	#init_type:E_CharacterInitType=E_CharacterInitType.IsNorm, plant_cell:PlantCell=null, garden_date:Dictionary={}) -> void:
	self.character_init_type = plant_init_para[E_PInitAttr.CharacterInitType]
	self.is_imitater_material = plant_init_para.get(E_PInitAttr.IsImitaterMaterial, false)
	self.is_zombie_mode = plant_init_para.get(E_PInitAttr.IsZombieMode, false)
	match character_init_type:
		E_CharacterInitType.IsNorm:
			self.plant_cell = plant_init_para[E_PInitAttr.PlantCell]
			self.row_col = plant_cell.row_col
			self.lane = plant_cell.row_col.x
		E_CharacterInitType.IsShow:
			### 南瓜背景-1,这里所有植物+1
			#z_index += 1
			pass
		E_CharacterInitType.IsGarden:
			### 南瓜背景-1,这里所有植物+1
			#z_index += 1
			garden_date_init = plant_init_para[E_PInitAttr.GardenDate]
			## 是否为水族馆背景，动画变化
			is_garden_aquarium = garden_date_init["curr_garden_bg_type"] == GardenManager.E_GardenBgType.Aquarium

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	## 发射子弹攻击组件影响植物眨眼
	## ⚠️ 类型用 AttackComponentBase 而不是 AttackComponentBulletBase：
	##    这里只用到 signal_change_is_attack（定义在基类上），
	##    写成具体子类会让「只播动画的组件」赋值失败并刷脚本错误。
	var attack_component :AttackComponentBase = get_node_or_null(^"AttackComponent")
	if attack_component:
		attack_component.signal_change_is_attack.connect(
			## 可以攻击时禁用眨眼
			func(value):blink_component.change_is_enabling(not value, ComponentNormBase.E_IsEnableFactor.Attack)
		)

	## 植物睡眠组件
	sleep_component.signal_is_sleep.connect(update_is_sleeping.bind(true))
	sleep_component.signal_not_is_sleep.connect(update_is_sleeping.bind(false))

	## 植物睡眠影响的组件
	for sleep_influence_component in sleep_component.sleep_influence_components:
		sleep_component.signal_is_sleep.connect(sleep_influence_component.disable_component.bind(ComponentNormBase.E_IsEnableFactor.Sleep))
		sleep_component.signal_not_is_sleep.connect(sleep_influence_component.enable_component.bind(ComponentNormBase.E_IsEnableFactor.Sleep))

## 初始化正常出战角色
func ready_norm():
	super()

	garden_component.queue_free()
	curr_be_attack_status = init_be_attack_status
	## 如果白天睡觉
	if is_sleep_in_day:
		sleep_component.judge_is_sleeping()
		_apply_sleep_pose_if_paused()

	GlobalUtils.update_plant_cell_slope_y_array(plant_cell, node2d_detect_in_slope)


## 软暂停中种下「白天睡觉」的蘑菇：AnimationTree（PAUSABLE）一帧都不推进，
## 画面停在场景保存的静态姿态上（白天那批存盘停在 idle = 睁眼，zzz 又是直接 visible=true，
## 于是"睁着眼睛睡觉"）。
##
## 夜里更绕：小喷菇/阳光菇/魅惑菇/胆小菇/水蘑菇这几株的 Start 出边是
## `Start → *_sleep`（条件 not is_show / not is_idle，而 ready_norm() 会把 is_idle 置 false），
## 再靠 `*_sleep → *_idle`（not is_sleeping，xfade_time 0.2）出来。
## advance() 一口气能把节点切到 *_idle，但闭眼贴图（Anim_sleep*）的 visible 是**离散属性**，
## 混合权重过半才翻转 —— 暂停中没人继续推混合，画面就永远停在闭眼那一帧
## （实测要累计约 0.5s 混合才翻，单次大步推不动，得 0.1 × 6 分步）。
##
## ⚠️ 一次性爆炸蘑菇（寒冰菇/毁灭菇，带 BombComponent）不能推：
## 毁灭菇 `*_idle → *_explode` 的条件是 not is_idle（种下后恒真），多推一帧就切进爆炸动画。
## 正常（未暂停）种下不需要这条：状态机本来就会自己把混合走完。
const SLEEP_POSE_FIRST_STEP := 0.008
const SLEEP_POSE_MIX_STEP := 0.1
const SLEEP_POSE_MIX_TIMES := 6

func _apply_sleep_pose_if_paused() -> void:
	if not get_tree().paused:
		return
	## ⚠️ 必须等 _ready() 之后的下一帧：_ready 期间 AnimationTree 的 r_cache 还没建好，
	## 这时 advance() 只能让状态机切节点，混合推不动。
	## 暂停中 process_frame 信号照发，所以这里等得到。
	await get_tree().process_frame
	if not is_inside_tree() or not get_tree().paused:
		return
	var anim_tree_node := get_node_or_null(^"AnimationTree") as AnimationTree
	if not is_instance_valid(anim_tree_node) or not anim_tree_node.active:
		return
	anim_tree_node.advance(SLEEP_POSE_FIRST_STEP)
	## 这一刻确实该睡觉（白天）：落在 *_sleep 上就对了
	if is_sleeping:
		return
	## 一次性爆炸蘑菇：多推会切进 *_explode
	if get_node_or_null(^"BombComponent") != null:
		return
	## 夜里：把 *_sleep → *_idle 的混合推完，闭眼贴图才会翻过去
	for i in SLEEP_POSE_MIX_TIMES:
		anim_tree_node.advance(SLEEP_POSE_MIX_STEP)

## 初始化展示角色
func ready_show():
	super()
	garden_component.queue_free()

## 初始化花园角色
func ready_garden():
	super()
	garden_component.init_garden_component(garden_date_init)
	sleep_component.signal_is_sleep.connect(garden_component.disable_component.bind(ComponentNormBase.E_IsEnableFactor.Sleep))
	sleep_component.signal_not_is_sleep.connect(garden_component.enable_component.bind(ComponentNormBase.E_IsEnableFactor.Sleep))
	## 🔴 睡眠要驱动 AnimationTree 的 is_sleeping，也就是切到 *_sleep（闭眼）动画。
	## 正常出战这两根线连在 ready_norm_signal_connect() 里，而 ready_garden() 走的不是那条路
	## （character_000_base.ready_garden 不调 ready_norm_signal_connect），于是：
	## SleepComponent.start_sleep() 照样把 Zzz 摆出来、照样 disable 生产组件，
	## 但 is_sleeping 恒为 false → 状态机的 idle → *_sleep 永远不触发 → 睁着眼睛睡觉。
	## 必须连在下面 judge_is_sleeping() 之前，否则第一帧的 emit 收不到。
	sleep_component.signal_is_sleep.connect(update_is_sleeping.bind(true))
	sleep_component.signal_not_is_sleep.connect(update_is_sleeping.bind(false))
	## 如果白天睡觉
	if is_sleep_in_day:
		sleep_component.judge_is_sleeping()
	shadow.visible = false

## 植物模仿者更新body颜色
func plant_imitater_update_body():
	body.imitater_update_material()

#endregion

#region 植物受伤、死亡
## 被蹦极僵尸偷走
func be_bungi()->Node2D:
	var body_copy:Node2D = body.duplicate()
	plant_cell.add_child(body_copy)
	body_copy.global_position = body.global_position
	## 走正常死亡流程，发射死亡信号，让one_plant_free自动清理格子
	is_death_free = true
	character_death()
	return body_copy

## 被僵尸啃食
## attack_value:伤害
## attack_zombie:攻击的僵尸
func be_zombie_eat(attack_value:int, _attack_zombie:Zombie000Base):
	if is_ultimate_invincible:
		return
	hp_component.Hp_loss(attack_value, Global.AttackMode.Penetration, true, false)

## 被僵尸啃食一次发光
func be_zombie_eat_once(attack_zombie:Zombie000Base):
	body.body_light()
	_be_zombie_eat_once_special(attack_zombie)


## 被僵尸啃食一次特殊效果,魅惑\大蒜\我是僵尸生产阳光
func _be_zombie_eat_once_special(_attack_zombie:Zombie000Base):
	pass

## 被压扁（巨人僵尸等）——大招期间无敌，不压扁也不死亡
func be_flattened():
	if is_ultimate_invincible:
		return
	super()

func be_flattened_from_enemy(_character:Character000Base):
	if is_ultimate_invincible:
		return
	super(_character)

## 植物死亡
func character_death():
	if is_ultimate_invincible:
		return
	## 发射死亡信号
	super()
	if is_instance_valid(hurt_box_component):
		## 要先删除碰撞器，否则僵尸攻击检测组件有问题
		hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.Death)
	if is_death_free:
		queue_free()

## 死亡不消失
func character_death_not_disappear():
	if is_ultimate_invincible:
		return
	is_death_free = false
	hp_component.Hp_loss_death()

## 死亡直接消失（巨人僵尸压扁等）
func character_death_disappear():
	if is_ultimate_invincible:
		return
	super()

#endregion

#region 与铲子\种植交互
## 被铲子威胁
func be_shovel_look():
	if Global.plant_be_shovel_front:
		z_index += 10
	body.set_other_color(BodyCharacter.E_ChangeColors.BeShovelLookColor, Color(2, 2, 2))

## 被铲子威胁结束
func be_shovel_look_end():
	if Global.plant_be_shovel_front:
		z_index -= 10
	body.set_other_color(BodyCharacter.E_ChangeColors.BeShovelLookColor, Color(1, 1, 1))

## 被铲子铲除,禁止亡语
func be_shovel_kill():
	if is_locked_by_imitater:
		return
	is_can_death_language = false
	hp_component.Hp_loss_death()

## 手持紫卡植物可以种植在该植物上
func preplant_purple_body_light_and_dark():
	if Global.plant_be_shovel_front:
		z_index += 10
	body.body_light_and_dark()

## 手持紫卡植物可以种植在该植物上结束
func preplant_purple_body_light_and_dark_end():
	if Global.plant_be_shovel_front:
		z_index -= 10
	body.body_light_and_dark_end()

#endregion
## 睡眠植物被咖啡豆唤醒
func coffee_bean_awake_up():
	is_being_woken_up = true
	var tween:Tween = create_tween()
	tween.tween_property(body, ^"scale:y", 0.8, 0.5)
	tween.tween_property(body, ^"scale:y", 1.2, 0.5)
	tween.tween_property(body, ^"scale:y", 1, 0.5)
	tween.tween_callback(func():
		sleep_component.wake_up_by_coffee()
		is_being_woken_up = false
	)


## 植物修改睡眠
func update_is_sleeping(new_is_sleeping:bool):
	self.is_sleeping = new_is_sleeping


#region 花园植物
## 满足当前需求
func satisfy_need(item: GardenManager.E_NeedItem):
	garden_component.satisfy_need(item)

## 获取当前花园植物数据
func get_curr_plant_data():
	return garden_component.get_curr_plant_data()
#endregion

## 获取植物存档数据
func gat_save_game_data_plant()->Dictionary:
	var save_game_data_plant:Dictionary = {}
	save_game_data_plant["plant_type"] = plant_type
	save_game_data_plant["curr_hp"] = hp_component.curr_hp
	save_game_data_plant["is_imitater_material"] = is_imitater_material
	return save_game_data_plant

## 读档植物数据
func load_game_data_plant(save_game_data_plant:Dictionary):
	hp_component.curr_hp = save_game_data_plant["curr_hp"]
	hp_component.signal_hp_loss.emit(hp_component.curr_hp, true)

#region 施肥大招系统
## 是否在施肥大招中
var _is_in_ultimate := false
## 大招粒子引用
var _ultimate_particles: GPUParticles2D
## 大招粒子Y偏移（子类可在场景或脚本中覆盖）
@export var ultimate_particle_y_offset: float = -35.0

## 是否在大招中（供外部查询）
func is_in_ultimate() -> bool:
	return _is_in_ultimate

## 子类重写：返回 true 表示该植物有大招，施肥后才会触发通用效果
func has_ultimate() -> bool:
	return false

## 施肥大招入口（通用逻辑：锁、无敌、高亮、粒子、音效），然后调用子类的 _on_fertilizer_ultimate
func start_fertilizer_ultimate() -> void:
	if _is_in_ultimate:
		return
	_is_in_ultimate = true
	is_ultimate_invincible = true
	## 软暂停期间施肥也要把大招演出来：动画组件临时解冻（暂停时才需要，未暂停时本来就是通的）
	if is_instance_valid(anim_component):
		anim_component.process_mode = Node.PROCESS_MODE_ALWAYS
	modulate = Color(1.5, 1.5, 1.5, 1)
	SoundManager.play_sfx_with_pool(SoundManager.SFXOtherMap[&"wakeup"], 10.0)
	_spawn_ultimate_particles()
	_on_fertilizer_ultimate()

## 子类重写：实现具体的大招效果，结束时调用 _end_ultimate()
func _on_fertilizer_ultimate() -> void:
	# 默认：1秒后结束（没有特殊效果的植物只有粒子+高亮）
	await get_tree().create_timer(1.0).timeout
	_end_ultimate()

## 结束大招（清理粒子、恢复高亮、解除无敌、解锁）
func _end_ultimate() -> void:
	if is_instance_valid(_ultimate_particles):
		_ultimate_particles.emitting = false
		_ultimate_particles.queue_free()
		_ultimate_particles = null
	## 动画组件收回冻结状态（软暂停下大招演完就重新静止）
	if is_instance_valid(anim_component):
		anim_component.process_mode = Node.PROCESS_MODE_PAUSABLE
	modulate = Color(1, 1, 1, 1)
	is_ultimate_invincible = false
	_is_in_ultimate = false

## 创建大招粒子
func _spawn_ultimate_particles() -> void:
	var particles := GPUParticles2D.new()
	particles.amount = 38
	particles.texture = load("res://assets/image/particles/Glow_particle2.png")
	particles.z_index = -1
	var material := ParticleProcessMaterial.new()
	material.particle_flag_disable_z = true
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	material.emission_ring_axis = Vector3(0, 0, 1)
	material.emission_ring_height = 0.0
	material.emission_ring_radius = 50.0
	material.emission_ring_inner_radius = 40.0
	material.emission_ring_cone_angle = 90.0
	material.radial_velocity_min = 20.0
	material.radial_velocity_max = 30.0
	material.gravity = Vector3(0, 0, 0)
	particles.process_material = material
	get_parent().add_child(particles)
	## 软暂停时施肥：粒子不能跟着冻住，否则大招看着像没触发
	particles.process_mode = Node.PROCESS_MODE_ALWAYS
	particles.global_position = global_position + Vector2(0, ultimate_particle_y_offset)
	particles.emitting = true
	_ultimate_particles = particles
#endregion
