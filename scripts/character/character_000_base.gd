extends Node2D
class_name Character000Base

#region 子节点
@onready var body: BodyCharacter = %Body
## 角色必备组件(受击盒子组件、血量组件)
@onready var hurt_box_component:HurtBoxComponent = %HurtBoxComponent

@onready var hp_component: HpComponent = %HpComponent
@onready var anim_component: AnimComponentBase = %AnimComponent

@onready var shadow: Sprite2D = %Shadow

## 计时器种类
enum E_TimerType{
	IceDecelerate,	## 冰冻减速
	IceFreeze,		## 冰冻停滞
	Butter,			## 黄油
	Wet,			## 水豌豆湿身
	Burn,			## 火焰灼烧
	FreezeReaction,	## 水冰冻结反应
	Paralyze,		## 电豌豆麻痹
	VortexSlow,		## 漩涡减速领域（藕花仙子大招）
}
## 减速相关计时器(第一次使用时创建)
var all_timer:Dictionary[E_TimerType, Timer] = {
	E_TimerType.IceDecelerate:null,
	E_TimerType.IceFreeze:null,
	E_TimerType.Butter:null,
	E_TimerType.Wet:null,
	E_TimerType.Burn:null,
	E_TimerType.FreezeReaction:null,
	E_TimerType.Paralyze:null,
	E_TimerType.VortexSlow:null,
}
#endregion

#region 基础属性

## 角色实际方向改变时,body方向为角色实际方向基础的body方向
@export_group("角色方向")
## 角色实际方向(1为默认方向,-1为反方向)被魅惑时改变方向
@export var direction_x_root := 1
## 不改变方向的节点(睡眠组件\血条显示),当角色实际方向改变时,将该组件方向修改回来
@export var node_no_change_direction:Array[Node2D]
## body方向(1为默认方向,-1为反方向)[舞王\花园使用]
@export var direction_x_body := 1
## 跟随body方向的节点(body\影子\灰烬)
@export var node_follow_body_direction:Array[Node2D]
## 是否为我是僵尸模式
var is_zombie_mode:=false

@export_group("角色速度")
## 角色速度随机范围
## 原版 PVZ 里植物动画播放速度和僵尸移动速度都是固定值，没有 ±10% 的浮动，
## 不同步靠各自的起始相位（种下 / 出场的先后）自然错开。
## 所以这里固定为 (1,1)：抽取结果恒为 1.0，等于该因子不参与计算。
## 攻击节奏本来就已经不走这个因子了（见 component_attack_base.get_attack_cd_speed_product），
## 现在动画速度、僵尸移动速度也一起固定。
## 若要回滚成旧手感：改成 Vector2(0.9, 1.1)。
@export var random_speed_range :Vector2 = Vector2(1, 1)
## 角色所在行
var lane:int = -1
## 速度改变量
var influence_speed_factors :Dictionary[E_Influence_Speed_Factor, float]= {
}
enum E_Influence_Speed_Factor{
	InitRandomSpeed,
	IceDecelerateSpeed,
	IceFreezeSpeed,
	HammerZombieSpeed,	## 锤僵尸模式修改速度
	ZamboniHp,		## 冰车僵尸血量变化时
	Butter,			## 黄油
	EatGarlic,		## 啃食大蒜后短时间停止
	OutBattlefield,	## 宽屏战场外僵尸移动加速
	ParalyzeSpeed,	## 电豌豆麻痹
	VortexSlow,		## 漩涡减速领域（藕花仙子大招）
}
## 漩涡减速的倍率：**只和寒冰豌豆对数值**（0.5 = 速度减半），
## 但不带任何冰系副作用 —— 不变蓝、不清火、不触发水冰冻结反应
const VORTEX_SLOW_FACTOR := 0.5
## 是否被魅惑
var is_hypno:bool = false
## 冰冻结束后减速时间（每次被冰冻时赋值）
var time_ice_end_decelerate := 5.0
## 冰冻特效
var ice_effect:IceEffect
## 湿身变色（检查器可调）
@export var wet_color: Color = Color(0.7, 0.85, 1.0)
## 湿身滴水特效
var water_effect:WaterEffect
## 灼烧变色（检查器可调）
@export var burn_color: Color = Color(1.25, 0.85, 0.6)
## 灼烧小火苗特效
var burn_effect:BurnEffect
## 水+冰冻结反应时长
@export var freeze_reaction_time: float = 1.0
## 电麻痹变色（检查器可调）
@export var paralyze_color: Color = Color(1.0, 0.9, 0.45)
## 冰冻/减速时身体变色（检查器可调）
@export var ice_color: Color = Color(0.5, 0.67, 1.0)

## 是否可以触发亡语(爆炸\大嘴花\铲子不可以触发)
var is_can_death_language:=true

## 速度改变信号 speed_factor_product: 速度系数乘积
signal signal_update_speed(speed_factor_product:float)

@export_group("动画状态")
@export var is_death:=false
@export var is_idle := true
## 是否为展示\花园状态
@export var is_show := false

## 角色死亡信号
signal signal_character_death()
## 角色被魅惑信号
signal signal_character_be_hypno()
## 角色方向更新信号，被魅惑时发出，血条、睡觉显示方向修改
signal signal_direction_x_root_update(direction_x:int)
## body方向更新信号
signal signal_direction_x_body_update(direction_x:int)
#region 更新角色方向
## 更新角色本体方向
func update_direction_x_root(direction_x:int):
	direction_x_root = direction_x
	scale.x = abs(scale.x) * sign(direction_x)
	signal_direction_x_root_update.emit(direction_x_root)

## 更新角色body方向
func update_direction_x_body(direction_x:int):
	direction_x_body = direction_x
	signal_direction_x_body_update.emit(direction_x_body)
#endregion

#region 展示show角色相关
@export_group("初始化类型相关")
enum E_CharacterInitType{
	IsNorm,		## 普通出战
	IsShow,		## 展示状态（关卡前展示、图鉴）
	IsGarden,	## 花园状态
}

## 角色初始化类型
@export var character_init_type :E_CharacterInitType = E_CharacterInitType.IsNorm
@export_group("斜面(屋顶)相关")
## 斜面移动的检测层面的组件(受击框,检测组件或非检测组件下的检测框)
@export var node2d_detect_in_slope:Array[Node2D]
#endregion

#endregion
func _ready() -> void:
	signal_character_death.connect(_on_character_death)
	hp_component.signal_hp_component_death.connect(_on_hp_component_death)
	match character_init_type:
		E_CharacterInitType.IsNorm:
			ready_norm()
		E_CharacterInitType.IsShow:
			ready_show()
		E_CharacterInitType.IsGarden:
			ready_garden()

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	## 角色根改变方向（修改为同样的值,方向不变）
	for node2d:Node2D in node_no_change_direction:
		signal_direction_x_root_update.connect(func(dir_x:int): node2d.scale.x = abs(node2d.scale.x) * sign(dir_x))

	## 角色body改变方向（修改为同样的值,保持和body方向一致）
	for node2d:Node2D in node_follow_body_direction:
		signal_direction_x_body_update.connect(func(dir_x:int): node2d.scale.x = abs(node2d.scale.x) * sign(dir_x))

	## 速度修改信号连接动画速度
	signal_update_speed.connect(anim_component.owner_update_speed)

	## 血量组件发射死亡信号
	hp_component.signal_hp_component_death.connect(character_death)

	## 被魅惑
	signal_character_be_hypno.connect(body.owner_be_hypno)

## 初始化正常出战角色
func ready_norm():
	ready_norm_signal_connect()
	is_show = false
	is_idle = false
	## 我是僵尸模式，随机速度变量为1
	if is_zombie_mode:
		random_speed_range = Vector2(1,1)
	## 舞王重写该方法，要在帧末尾调用，不然会保存
	call_deferred("init_random_speed")

## 初始化展示角色
func ready_show():
	is_show = true
	is_idle = true
	hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.InitType)

## 初始化花园角色
func ready_garden():
	is_show = true
	is_idle = true
	hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.InitType)

## 随机初始化角色速度
func init_random_speed():
	#print("随机初始化角色速度")
	## 初始化角色速度
	update_speed_factor(randf_range(random_speed_range.x, random_speed_range.y), E_Influence_Speed_Factor.InitRandomSpeed)

## 修改速度，发射信号
func update_speed_factor(value: float, influent_speed_factor:E_Influence_Speed_Factor) -> void:
	influence_speed_factors[influent_speed_factor] = value
	signal_update_speed.emit(GlobalUtils.get_dic_product(influence_speed_factors))

#region 死亡、受击相关
## 亡语
func death_language():
	pass

## 角色死亡,子类继承重写
func character_death():
	is_death = true
	## 死亡时摘除身上所有状态粒子特效，保留变色
	remove_status_effects()
	signal_character_death.emit()
	#call_deferred("emit_signal", "signal_character_death")
	if is_can_death_language:
		death_language()

## 被攻击至死亡(大保龄球)
func be_attack_to_death(trigger_be_attack_SFX:=true):
	hp_component.Hp_loss(hp_component.get_all_hp(), Global.AttackMode.Norm, true, trigger_be_attack_SFX)

## 死亡不消失(海草\被碾压)
func character_death_not_disappear():
	pass

## 死亡直接消失
func character_death_disappear():
	hp_component.Hp_loss_death(false)
	queue_free()

## 被子弹攻击
## [param element] 伤害元素，只决定伤害飘字颜色，不影响结算
func be_attacked_bullet(attack_value:int, bullet_mode:Global.AttackMode=Global.AttackMode.Norm, is_drop:bool=true, trigger_be_attack_SFX:=true, element:int=Global.E_DamageElement.Normal):
	hp_component.Hp_loss(attack_value, bullet_mode, is_drop, trigger_be_attack_SFX, true, element)
	body.body_light()

## 被锤子攻击(伤害值不生效)
func be_attacked_hammer(attack_value:int):
	## 标上伤害来源（关卡结束的伤害统计）
	var prev_source := Global.push_damage_source(Global.DAMAGE_SOURCE_HAMMER)
	hp_component.Hp_loss(attack_value, Global.AttackMode.Hammer, true, true)
	Global.pop_damage_source(prev_source)
	body.body_light()
	return is_death


## 被僵尸啃食
## attack_value:伤害
## attack_zombie:攻击的僵尸
func be_zombie_eat(attack_value:int, _attack_zombie:Zombie000Base):
	hp_component.Hp_loss(attack_value, Global.AttackMode.Penetration, true, false)

## 被僵尸啃食一次发光
func be_zombie_eat_once(_attack_zombie:Zombie000Base):
	body.body_light()

## 被魅惑
func be_hypno():
	is_hypno = true
	signal_character_be_hypno.emit()
	update_direction_x_root(-1)

	#hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.Hypno)
	#hurt_box_component.enable_component(ComponentNormBase.E_IsEnableFactor.Hypno)

## 被压扁
## [character:Character000Base] 发动攻击的角色
func be_flattened_from_enemy(_character:Character000Base):
	be_flattened()

## 植物被压扁，无敌人(罐子压扁)
func be_flattened():
	body.be_flattened_body()
	## 角色死亡消失
	character_death_disappear()

#endregion


#region 速度修改相关
## 漩涡减速领域（藕花仙子大招的水漩涡）
##
## 和 `be_ice_decelerate()` 的区别 —— 这里**只有速度因子**：
##   不变冰蓝色、不清灼烧、不 `_try_freeze_reaction()`、不碰湿身。
##   漩涡是水不是冰，挂上冰色或触发水冰冻结都会让玩家以为这是冰系。
##
## 它是**物理领域**：减速跟着漩涡走，僵尸走出矩形、或漩涡消失，减速立刻结束。
## 所以这里用「来源登记」而不是长时间计时器 —— 每只漩涡每帧登记一次自己，
## 离开/销毁时 `clear_vortex_slow()` 把登记摘掉，登记表空了立刻还原速度。
## 两个漩涡重叠时，先出的那个摘掉自己不会误清另一个（引用还在）。
##
## [source] 造成减速的漩涡节点；[time] 兜底时长（只在漩涡被异常移除时生效）
var _vortex_slow_sources: Dictionary = {}

func be_vortex_slow(source: Object, time: float = 0.5) -> void:
	_vortex_slow_sources[source] = true
	if not is_instance_valid(all_timer[E_TimerType.VortexSlow]):
		all_timer[E_TimerType.VortexSlow] = GlobalUtils.create_new_timer_once(self, _on_vortex_slow_timer_timeout)
	if all_timer[E_TimerType.VortexSlow].time_left < time:
		all_timer[E_TimerType.VortexSlow].start(time)
		## 已经在减速就别重复发信号（领域每帧都会调到这里）
		if not is_equal_approx(influence_speed_factors.get(E_Influence_Speed_Factor.VortexSlow, 1.0), VORTEX_SLOW_FACTOR):
			update_speed_factor(VORTEX_SLOW_FACTOR, E_Influence_Speed_Factor.VortexSlow)

## 某只漩涡不再影响我了（走出矩形 / 漩涡销毁）。还有别的漩涡登记着就继续慢着
func clear_vortex_slow(source: Object) -> void:
	_vortex_slow_sources.erase(source)
	if _vortex_slow_sources.is_empty():
		_on_vortex_slow_timer_timeout()

## 兜底计时器到期：把已经销毁的漩涡从登记表里剔除，剩下的还在罩着就继续慢
func _on_vortex_slow_timer_timeout() -> void:
	for s in _vortex_slow_sources.keys():
		if not is_instance_valid(s):
			_vortex_slow_sources.erase(s)
	if not _vortex_slow_sources.is_empty():
		return
	if is_instance_valid(all_timer[E_TimerType.VortexSlow]):
		all_timer[E_TimerType.VortexSlow].stop()
	update_speed_factor(1.0, E_Influence_Speed_Factor.VortexSlow)

## 被冰冻减速
func be_ice_decelerate(time:float, from_pea := false):
	_remove_burn_status()
	update_speed_factor(0.5, E_Influence_Speed_Factor.IceDecelerateSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, ice_color)
	if not is_instance_valid(all_timer[E_TimerType.IceDecelerate]):
		all_timer[E_TimerType.IceDecelerate] = GlobalUtils.create_new_timer_once(self, _on_ice_decelerate_timer_timeout)
	if all_timer[E_TimerType.IceDecelerate].time_left < time:
		all_timer[E_TimerType.IceDecelerate].start(time)
	## 冰色优先，隐藏水色但保留水珠
	_refresh_wet_color_visibility()
	## 水冰共存触发冻结反应
	_try_freeze_reaction()

## 冰冻减速计时器结束
func _on_ice_decelerate_timer_timeout() -> void:
	update_speed_factor(1.0, E_Influence_Speed_Factor.IceDecelerateSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, Color(1, 1, 1))
	_refresh_wet_color_visibility()

## 被冰冻控制
func be_ice_freeze(time:float, new_time_ice_end_decelerate:float):
	_remove_burn_status()
	## 被冰冻掉20血
	hp_component.Hp_loss(20, Global.AttackMode.Real, true, false, true, Global.E_DamageElement.Ice)

	self.time_ice_end_decelerate = new_time_ice_end_decelerate
	update_speed_factor(0.0, E_Influence_Speed_Factor.IceFreezeSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, ice_color)
	if not is_instance_valid(all_timer[E_TimerType.IceFreeze]):
		all_timer[E_TimerType.IceFreeze] = GlobalUtils.create_new_timer_once(self, _on_ice_freeze_timer_timeout)

	if all_timer[E_TimerType.IceFreeze].time_left < time:
		all_timer[E_TimerType.IceFreeze].start(time)

	## 冰冻特效
	if is_instance_valid(ice_effect):
		ice_effect.queue_free()
	## 冰冻效果
	ice_effect = SceneRegistry.ICE_EFFECT.instantiate()
	add_child(ice_effect)
	ice_effect = ice_effect
	ice_effect.start_ice_effect(time)
	_refresh_wet_color_visibility()

## 冰冻控制计时器结束
func _on_ice_freeze_timer_timeout() -> void:
	update_speed_factor(1.0, E_Influence_Speed_Factor.IceFreezeSpeed)
	be_ice_decelerate(time_ice_end_decelerate)

## 取消冰冻减速(火焰豌豆\辣椒)
func cancel_ice():
	if is_instance_valid(all_timer[E_TimerType.FreezeReaction]) and all_timer[E_TimerType.FreezeReaction].time_left != 0:
		all_timer[E_TimerType.FreezeReaction].stop()
		_on_freeze_reaction_timer_timeout()
	if is_instance_valid(all_timer[E_TimerType.IceFreeze]) and all_timer[E_TimerType.IceFreeze].time_left != 0:
		all_timer[E_TimerType.IceFreeze].stop()
		_on_ice_freeze_timer_timeout()
		if is_instance_valid(ice_effect):
			ice_effect.queue_free()
	if is_instance_valid(all_timer[E_TimerType.IceDecelerate]) and all_timer[E_TimerType.IceDecelerate].time_left != 0:
		all_timer[E_TimerType.IceDecelerate].stop()
		_on_ice_decelerate_timer_timeout()

## 取消湿身（火属性干燥）
func cancel_wet():
	if is_instance_valid(all_timer[E_TimerType.Wet]) and all_timer[E_TimerType.Wet].time_left != 0:
		all_timer[E_TimerType.Wet].stop()
		_on_wet_timer_timeout()

## 取消灼烧（电火点爆时消耗火苗）
func cancel_burn():
	_remove_burn_status()

## 移除冰冻状态（颜色+特效+计时），不触发冰冻→减速转换
func _remove_ice_status():
	if is_instance_valid(all_timer[E_TimerType.IceFreeze]) and all_timer[E_TimerType.IceFreeze].time_left != 0:
		all_timer[E_TimerType.IceFreeze].stop()
	if is_instance_valid(all_timer[E_TimerType.FreezeReaction]) and all_timer[E_TimerType.FreezeReaction].time_left != 0:
		all_timer[E_TimerType.FreezeReaction].stop()
	if is_instance_valid(all_timer[E_TimerType.IceDecelerate]) and all_timer[E_TimerType.IceDecelerate].time_left != 0:
		all_timer[E_TimerType.IceDecelerate].stop()
	## 还原速度，避免僵尸永久减速/冻结
	update_speed_factor(1.0, E_Influence_Speed_Factor.IceFreezeSpeed)
	update_speed_factor(1.0, E_Influence_Speed_Factor.IceDecelerateSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, Color(1, 1, 1))
	if is_instance_valid(ice_effect):
		ice_effect.queue_free()
	_refresh_wet_color_visibility()

## 移除湿身状态
func _remove_wet_status():
	if is_instance_valid(all_timer[E_TimerType.Wet]) and all_timer[E_TimerType.Wet].time_left != 0:
		all_timer[E_TimerType.Wet].stop()
	body.set_other_color(BodyCharacter.E_ChangeColors.WetColor, Color(1, 1, 1))
	if is_instance_valid(water_effect):
		water_effect.queue_free()

## 移除灼烧状态
func _remove_burn_status():
	if is_instance_valid(all_timer[E_TimerType.Burn]) and all_timer[E_TimerType.Burn].time_left != 0:
		all_timer[E_TimerType.Burn].stop()
	body.set_other_color(BodyCharacter.E_ChangeColors.BurnColor, Color(1, 1, 1))
	if is_instance_valid(burn_effect):
		burn_effect.queue_free()

## 当前是否有冰冻/减速状态
func _is_ice_active() -> bool:
	return (is_instance_valid(all_timer[E_TimerType.IceFreeze]) and all_timer[E_TimerType.IceFreeze].time_left != 0) \
		or (is_instance_valid(all_timer[E_TimerType.IceDecelerate]) and all_timer[E_TimerType.IceDecelerate].time_left != 0) \
		or (is_instance_valid(all_timer[E_TimerType.FreezeReaction]) and all_timer[E_TimerType.FreezeReaction].time_left != 0)

## 当前是否有湿身状态
func _is_wet_active() -> bool:
	return is_instance_valid(all_timer[E_TimerType.Wet]) and all_timer[E_TimerType.Wet].time_left != 0

## 当前是否有灼烧状态
func _is_burn_active() -> bool:
	return is_instance_valid(all_timer[E_TimerType.Burn]) and all_timer[E_TimerType.Burn].time_left != 0

## 是否附着湿身（供外部查询）
func is_wet() -> bool:
	return _is_wet_active()

## 是否附着灼烧（供外部查询）
func is_burn() -> bool:
	return _is_burn_active()

## 湿身剩余时间
func get_wet_remaining() -> float:
	if _is_wet_active():
		return all_timer[E_TimerType.Wet].time_left
	return 0.0

## 灼烧剩余时间
func get_burn_remaining() -> float:
	if _is_burn_active():
		return all_timer[E_TimerType.Burn].time_left
	return 0.0

## 水色只在“湿身且未冰冻”时显示，冰色优先
func _refresh_wet_color_visibility():
	if _is_wet_active() and not _is_ice_active():
		body.set_other_color(BodyCharacter.E_ChangeColors.WetColor, wet_color)
	else:
		body.set_other_color(BodyCharacter.E_ChangeColors.WetColor, Color(1, 1, 1))

## 水+冰冻结反应：湿身且带冰时短暂定身
## 续期规则和麻痹一致：剩余不足就刷新到满，取最大值、不叠加
func _try_freeze_reaction():
	## 必须是「真水 + 真冰」。这里不能用 _is_ice_active()：它把 FreezeReaction
	## 自己也算作冰，会导致冻结期间只要还被水打中就能自我续期，永久定身。
	if not _is_wet_active() or not _has_ice_source():
		return
	## 已经在冻结中且剩余还是满的（同一帧内重复调用），不用再刷新
	if is_instance_valid(all_timer[E_TimerType.FreezeReaction]) \
			and all_timer[E_TimerType.FreezeReaction].time_left >= freeze_reaction_time:
		return
	update_speed_factor(0.0, E_Influence_Speed_Factor.IceFreezeSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, ice_color)
	if not is_instance_valid(all_timer[E_TimerType.FreezeReaction]):
		all_timer[E_TimerType.FreezeReaction] = GlobalUtils.create_new_timer_once(self, _on_freeze_reaction_timer_timeout)
	all_timer[E_TimerType.FreezeReaction].start(freeze_reaction_time)
	## 冰晶特效（续期时也重播，否则特效会先于状态消失）
	if is_instance_valid(ice_effect):
		ice_effect.queue_free()
	ice_effect = SceneRegistry.ICE_EFFECT.instantiate()
	add_child(ice_effect)
	ice_effect.start_ice_effect(freeze_reaction_time)

## 是否有「真正的」冰来源（寒冰菇冰冻 / 冰豌豆减速），不含冻结反应本身
func _has_ice_source() -> bool:
	return (is_instance_valid(all_timer[E_TimerType.IceFreeze]) and all_timer[E_TimerType.IceFreeze].time_left != 0) \
		or (is_instance_valid(all_timer[E_TimerType.IceDecelerate]) and all_timer[E_TimerType.IceDecelerate].time_left != 0)

## 冻结反应结束
func _on_freeze_reaction_timer_timeout() -> void:
	## 寒冰菇的全体冰冻和水冰冻结共用 IceFreezeSpeed 这同一个速度开关。
	## 寒冰菇的计时器还在跑时不能把开关解放，否则它的 3 秒冰冻会被这里提前打断，
	## 变成「僵尸还是冰蓝色、但已经能走能啃植物」。
	if not (is_instance_valid(all_timer[E_TimerType.IceFreeze]) and all_timer[E_TimerType.IceFreeze].time_left != 0):
		update_speed_factor(1.0, E_Influence_Speed_Factor.IceFreezeSpeed)
	## 冰减速还在就保持冰色，否则恢复正常色
	if _is_ice_active():
		body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, ice_color)
	else:
		body.set_other_color(BodyCharacter.E_ChangeColors.IceColor, Color(1, 1, 1))
	_refresh_wet_color_visibility()

## 被水打湿，持续滴水
func be_wet(time:float, from_pea := false):
	_remove_burn_status()
	if not is_instance_valid(all_timer[E_TimerType.Wet]):
		all_timer[E_TimerType.Wet] = GlobalUtils.create_new_timer_once(self, _on_wet_timer_timeout)
	if all_timer[E_TimerType.Wet].time_left < time:
		all_timer[E_TimerType.Wet].start(time)
	if is_instance_valid(water_effect):
		water_effect.queue_free()
	water_effect = SceneRegistry.WATER_EFFECT.instantiate()
	add_child(water_effect)
	## 巨人/小鬼按体型微调水滴（要等节点进树后 @onready 才有效）
	if self is Zombie000Base:
		water_effect.configure_for_zombie_type((self as Zombie000Base).zombie_type)
	water_effect.start_water_effect(time)
	_refresh_wet_color_visibility()
	## 水冰共存触发冻结反应
	_try_freeze_reaction()

## 湿身结束
func _on_wet_timer_timeout() -> void:
	body.set_other_color(BodyCharacter.E_ChangeColors.WetColor, Color(1, 1, 1))
	if is_instance_valid(water_effect):
		water_effect.queue_free()

## 被火焰灼烧，身上点燃小火苗
func be_burn(time:float, from_pea := false):
	_remove_ice_status()
	_remove_wet_status()
	body.set_other_color(BodyCharacter.E_ChangeColors.BurnColor, burn_color)
	if not is_instance_valid(all_timer[E_TimerType.Burn]):
		all_timer[E_TimerType.Burn] = GlobalUtils.create_new_timer_once(self, _on_burn_timer_timeout)
	if all_timer[E_TimerType.Burn].time_left < time:
		all_timer[E_TimerType.Burn].start(time)
	if is_instance_valid(burn_effect):
		burn_effect.queue_free()
	burn_effect = SceneRegistry.BURN_EFFECT.instantiate()
	add_child(burn_effect)
	## 巨人/小鬼等按体型微调火苗（要等节点进树后 @onready 才有效）
	if self is Zombie000Base:
		burn_effect.configure_for_zombie_type((self as Zombie000Base).zombie_type)
	burn_effect.start_burn_effect(time)

## 灼烧结束
func _on_burn_timer_timeout() -> void:
	body.set_other_color(BodyCharacter.E_ChangeColors.BurnColor, Color(1, 1, 1))
	if is_instance_valid(burn_effect):
		burn_effect.queue_free()

## 电豌豆麻痹：瞬时控制，不附着元素
func be_paralyze(time:float):
	update_speed_factor(0.0, E_Influence_Speed_Factor.ParalyzeSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.ParalyzeColor, paralyze_color)
	if not is_instance_valid(all_timer[E_TimerType.Paralyze]):
		all_timer[E_TimerType.Paralyze] = GlobalUtils.create_new_timer_once(self, _on_paralyze_timer_timeout)
	if all_timer[E_TimerType.Paralyze].time_left < time:
		all_timer[E_TimerType.Paralyze].start(time)

## 麻痹结束
func _on_paralyze_timer_timeout() -> void:
	update_speed_factor(1.0, E_Influence_Speed_Factor.ParalyzeSpeed)
	body.set_other_color(BodyCharacter.E_ChangeColors.ParalyzeColor, Color(1, 1, 1))

## 角色死亡时停止滴水，但保留湿身颜色
func _on_character_death():
	remove_status_effects()

## 血条判定死亡时（所有死亡路径兜底）摘除状态粒子特效
func _on_hp_component_death():
	remove_status_effects()

## 移除角色身上的状态粒子特效（水珠、冰晶等），不还原颜色
func remove_status_effects():
	if is_instance_valid(water_effect):
		water_effect.queue_free()
	if is_instance_valid(ice_effect):
		ice_effect.queue_free()
	if is_instance_valid(burn_effect):
		burn_effect.queue_free()

#endregion
