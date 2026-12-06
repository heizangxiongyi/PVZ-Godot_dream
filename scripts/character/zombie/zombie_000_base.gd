extends Character000Base
class_name Zombie000Base


@onready var attack_component: AttackComponentBase = %AttackComponent
@onready var hp_stage_change_component: HpStageChangeComponent = %HpStageChangeComponent
@onready var charred_component: CharredComponent = %CharredComponent
@onready var move_component: MoveComponent = %MoveComponent
@onready var swim_box_component: SwimBoxComponent = %SwimBoxComponent
@onready var drop_item_component: DropItemComponent = %DropItemComponent

#region 僵尸类基础属性
@export var zombie_type:Global.ZombieType
## 僵尸基础属性参数，_ready初始化
@export_group("僵尸基础属性")
## 是否忽略梯子,即可以攻击梯子下的植物
@export var is_ignore_ladder:=false
## 是否为小僵尸大麻烦的小僵尸(速度翻倍,大小,血量减半)
var is_mini_zombie:= false
## 是否为罐子创建的僵尸
var is_pot_zombie:=false
## 是否正在从地下出现
var is_body_up_from_ground := false

@export_subgroup("僵尸铁器")
## 僵尸铁器类型
@export var iron_type:Global.IronType = Global.IronType.Null
## 僵尸铁器节点
@export var iron_node:IronNode
@export_subgroup("僵尸初始化状态")
## 僵尸初始化状态（从1[is_norm] 开始，被攻击时是否能被攻击到的属性）
@export var init_be_attack_status :E_BeAttackStatusZombie = E_BeAttackStatusZombie.IsNorm
## 僵尸出生波次
var curr_wave:=-1
## 是否已被三叶草吹走。三叶草现在是**持续生效**（每帧扫一遍空中僵尸），
## 没有这个标记的话同一只气球会被反复 be_blow_away()，每帧叠一层飞走 Tween。
var is_blown_away_by_blover:bool = false
## 僵尸当前状态
var curr_be_attack_status:E_BeAttackStatusZombie=E_BeAttackStatusZombie.IsNorm:
	set(value):
		curr_be_attack_status = value
		signal_status_update.emit()

## 当前僵尸所在行，陆地、水池
var curr_zombie_row_type:Global.ZombieRowType=Global.ZombieRowType.Land
## 水路两栖僵尸当前行为水路时body变化
@export var body_change_on_pool:ResourceBodyChange

## 是否可以触发倭瓜位置判定，默认都为否，可以跳跃的僵尸跳跃组件跳跃后修改为否
@export var is_trigger_squash_pos_judge := false
## 是否可以高建国强行停止跳跃判定，默认都为否，可以跳跃的僵尸跳跃组件跳跃后修改为否
@export var is_trigger_tall_nut_stop_jump := false

## 状态更新信号
signal signal_status_update
## 行更新信号
signal signal_lane_update
#func _update_lane(new_lane):
	#lane = new_lane
	#signal_lane_update.emit()

## 僵尸掉血信号（只有僵尸使用）,参数为损失的血量值
signal signal_zombie_hp_loss(all_loss_hp:int, wave:int)

#endregion

#region 角色枚举
## 检测攻击时，根据状态判断是否可以攻击
enum E_BeAttackStatusZombie{
	IsNorm = 1,		## 正常
	IsJump = 2,		## 跳跃
	IsDownPool = 4,		## 水下
	IsSky = 8,			## 空中
	IsDownGround = 16,	## 地下
	IsJumpInPool = 32,	## 跳入泳池,该状态无法被高建国拦截
}

#endregion

#region 僵尸动画状态参数
@export_group("动画状态")
## 默认为移动状态,is_walk由多种状态控制
@export var is_walk := true
@export var is_attack := false:
	set(value):
		is_attack = value
		_judge_is_walk()
@export var is_swimming := false
##是否为珊瑚僵尸
var is_seaweed:=false
## 父类通用
#var is_death := false

## 被炸死
var is_bomb_death := false:
	set(value):
		is_bomb_death = value
		_judge_is_walk()

## is_walk由is_attack 和 is_bomb_death控制
func _judge_is_walk():
	is_walk = not is_attack and not is_bomb_death

#endregion

@export_group("入场音效")
@export var sfx_enter_name:StringName
## 入场音效
var sfx_enter:AudioStreamPlayer
var is_sfxing:=false
## 停止入场音效(死亡\失去小丑盒子)
func _stop_sfx_enter():
	if is_sfxing:
		sfx_enter.stop()

@export_group("其他")
@export_subgroup("黄油")
## 头的可能的节点路径,黄油糊脸使用,若路径都不对,新增一个对应的路径
var head1_path_candidate:Array[NodePath] = [
	"Body/BodyCorrect/Anim_head/Anim_head1",
	"Body/BodyCorrect/Anim_head1",
	"Body/BodyCorrect/Zombie_head",
	"Body/BodyCorrect/Head/Anim_head1",
	"Body/BodyCorrect/Zombie_catapult_driver_head",
]
## 头的节点
var head_node:Node2D
## 黄油节点,
var butter_splat:Node2D

## 僵尸初始化属性
enum E_ZInitAttr{
	CharacterInitType,	## 角色初始化类型（正常、展示）
	Lane,				## 僵尸行
	CurrZombieRowType,	## 僵尸所在行属性（水、陆地）
	CurrWave,			## 僵尸波次
	IsMiniZombie,		## 是否为小僵尸大麻烦的小僵尸
	IsPotZombie,		## 是否为罐子生成的僵尸，小丑瞬爆
	IsZombieMode,		## 是否为我是僵尸模式的僵尸，气球落地,撑杆食脑
}

## 修改初始化状态，在添加到场景树之前调用
func init_zombie(zombie_init_para:Dictionary):
	self.character_init_type = zombie_init_para.get(E_ZInitAttr.CharacterInitType, E_CharacterInitType.IsNorm)
	self.is_mini_zombie = zombie_init_para.get(E_ZInitAttr.IsMiniZombie, false)
	match self.character_init_type:
		E_CharacterInitType.IsNorm:
			self.is_pot_zombie = zombie_init_para.get(E_ZInitAttr.IsPotZombie, false)
			self.is_zombie_mode = zombie_init_para.get(E_ZInitAttr.IsZombieMode, false)
			self.lane = zombie_init_para.get(E_ZInitAttr.Lane, -1)
			if zombie_init_para.has(E_ZInitAttr.CurrZombieRowType):
				self.curr_zombie_row_type = zombie_init_para[E_ZInitAttr.CurrZombieRowType]
			else:
				self.curr_zombie_row_type = Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_row_type
			self.curr_wave = zombie_init_para.get(E_ZInitAttr.CurrWave, -1)


func _ready() -> void:
	if is_mini_zombie:
		update_mini_zombie()
	super()
	##INFO: 检测是否有头节点
	var is_have_head:=false
	for head1_path:NodePath in head1_path_candidate:
		if has_node(head1_path):
			head_node = get_node(head1_path)
			is_have_head = true
			break
	if not is_have_head:
		printerr(name, "没有获取头节点")

## 初始化正常出战角色
func ready_norm():
	super()
	var is_have_head:=false
	for head1_path:NodePath in head1_path_candidate:
		if has_node(head1_path):
			head_node = get_node(head1_path)
			is_have_head = true
			break
	if not is_have_head:
		printerr(name, "没有获取头节点")
	curr_be_attack_status = init_be_attack_status
	## 若生成位置在斜面中,生成时修正斜面位置
	if is_instance_valid(Global.main_game.main_game_slope):
		## 获取对应位置的斜面y相对位置
		var slope_y_first = Global.main_game.main_game_slope.get_all_slope_y(global_position.x)
		move_y_zombie(slope_y_first)
	## 僵尸普通攻击组件连接信号
	if attack_component is AttackComponentZombieNorm:
		## 攻击组件是否攻击梯子下僵尸
		attack_component.init_attack_component(is_ignore_ladder)

	## 两栖类僵尸在水路时变化
	if Global.get_zombie_info(zombie_type, Global.ZombieInfoAttribute.ZombieRowType) == Global.ZombieRowType.Both:
		if body_change_on_pool != null:
			zombie_row_type_both_body_update()

	## 舞王僵尸会报错，当前帧最后调用
	call_deferred("judge_battlefield_update_speed")

## 被冰冻控制（寒冰菇 / 冰系技能）
## 原版规则：20 点冰冻伤害所有僵尸都吃，冻不冻住、减不减速按僵尸类型区分
## 载具类（冰车、雪橇车）只吃伤害，既不定身也不减速
func be_ice_freeze(time:float, new_time_ice_end_decelerate:float):
	match zombie_type:
		Global.ZombieType.Z013Zamboni, Global.ZombieType.Z014Bobsled, Global.ZombieType.Z1001BobsledSingle:
			_remove_burn_status()
			## 被冰冻掉20血
			hp_component.Hp_loss(20, Global.AttackMode.Real, true, false, true, Global.E_DamageElement.Ice)
			return
	super(time, new_time_ice_end_decelerate)

## 两栖类僵尸body变化
func zombie_row_type_both_body_update():
	## 水路时body变化
	if curr_zombie_row_type == Global.ZombieRowType.Pool:
		for sprite_path in body_change_on_pool.sprite_appear:
			var sprite = get_node(sprite_path)
			sprite.visible = true

		for sprite_path in body_change_on_pool.sprite_disappear:
			var sprite = get_node(sprite_path)
			sprite.visible = false
	else:

		for sprite_path in body_change_on_pool.sprite_appear:
			var sprite = get_node(sprite_path)
			sprite.visible = false

		for sprite_path in body_change_on_pool.sprite_disappear:
			var sprite = get_node(sprite_path)
			sprite.visible = true


## 按僵尸当前实际所在的水陆环境实时更新外观。
## 漩涡的目标行只负责逻辑归属，不能提前决定泳圈是否显示。
func update_zombie_row_type_realtime(new_row_type: Global.ZombieRowType) -> void:
	curr_zombie_row_type = new_row_type
	if Global.get_zombie_info(zombie_type, Global.ZombieInfoAttribute.ZombieRowType) == Global.ZombieRowType.Both \
			and body_change_on_pool != null:
		zombie_row_type_both_body_update()

#region 宽屏下僵尸是否在战场外
## 判断是否在战场的计时器，每0.3秒判断一次
var judge_battlefield_timer:Timer
## 进入战场信号
signal signal_enter_battlefield

## 僵尸判断宽屏战场外移动加速
func judge_battlefield_update_speed():
	if global_position.x >= 800:
		## 初始化角色速度
		update_speed_factor(2, E_Influence_Speed_Factor.OutBattlefield)
		judge_battlefield_timer = Timer.new()
		judge_battlefield_timer.name = "judge_battlefield_timer"
		judge_battlefield_timer.wait_time = 0.3
		judge_battlefield_timer.one_shot = false
		judge_battlefield_timer.timeout.connect(_on_judge_battlefield_timer_timeout)
		add_child(judge_battlefield_timer)
		judge_battlefield_timer.start()
		## 等待进入战场
		await signal_enter_battlefield
		update_speed_factor(1, E_Influence_Speed_Factor.OutBattlefield)

func _on_judge_battlefield_timer_timeout():
	#print("判断一次是否进入战场")
	if global_position.x < 800:
		signal_enter_battlefield.emit()
		judge_battlefield_timer.queue_free()

#endregion

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	## 入场音效相关
	if not sfx_enter_name.is_empty():
		## 入场音效
		sfx_enter = SoundManager.play_character_SFX(sfx_enter_name)
		## 同一帧多次播放同一音效时不播放新音效
		if sfx_enter:
			is_sfxing = true
			sfx_enter.finished.connect(func():is_sfxing = false)
			hp_component.signal_hp_component_death.connect(_stop_sfx_enter)

	hp_component.signal_zombie_hp_loss.connect(func(hp_loss:int): signal_zombie_hp_loss.emit(hp_loss, curr_wave))
	## 角色死亡时禁用攻击组件
	hp_component.signal_hp_component_death.connect(attack_component.disable_component.bind(ComponentNormBase.E_IsEnableFactor.Death))
	## 攻击组件
	attack_component.signal_change_is_attack.connect(move_component.update_move_factor.bind(move_component.E_MoveFactor.IsAttack))
	attack_component.signal_change_is_attack.connect(change_is_attack)
	hurt_box_component = hurt_box_component as HurtBoxComponentZombie
	## 攻击时受击组件
	attack_component.signal_change_is_attack.connect(hurt_box_component.change_area_attack_appear)

	## 死亡时取消黄油
	hp_component.signal_hp_component_death.connect(death_stop_butter)

	## 血量状态变化组件
	hp_component.signal_hp_loss.connect(hp_stage_change_component.judge_body_change)
	## 防具血量状态变化组件
	hp_component.signal_hp_armor1_loss.connect(hp_stage_change_component.judge_body_change_armor.bind(true))
	hp_component.signal_hp_armor2_loss.connect(hp_stage_change_component.judge_body_change_armor.bind(false))

	## 当前动画结束时，移动组件改变移动状态
	anim_component.signal_animation_finished.connect(move_component._on_animation_finished)

	## 被魅惑信号
	signal_character_be_hypno.connect(hurt_box_component.owner_be_hypno)
	signal_character_be_hypno.connect(attack_component.owner_be_hypno)
	signal_character_be_hypno.connect(move_component._walking_start)

	## 游泳信号
	swim_box_component.signal_change_is_swimming.connect(change_is_swimming)

	## 铁器防具
	match iron_type:
		Global.IronType.IronArmor1:
			hp_component.signal_armor1_death.connect(func():iron_type=Global.IronType.Null)
		Global.IronType.IronArmor2:
			hp_component.signal_armor2_death.connect(func():iron_type=Global.IronType.Null)

	## 手持防具(铁网门、梯子、报纸)被打掉后，蓝色调试矩形一并隐藏
	## 没有 DebugBlueRect 的僵尸走 get_node_or_null 会拿到 null，无副作用
	hp_component.signal_armor2_death.connect(hide_debug_blue_rect)

	## 掉落战利品
	hp_component.signal_hp_component_death.connect(drop_item_component.drop_coin)
	hp_component.signal_hp_component_death.connect(drop_item_component.drop_garden_plant)

	## 移动僵尸本体y位置,修改对应检测层面节点位置
	move_component.signal_move_body_y.connect(move_y_zombie)

	## 对移动速度影响,只对速度移动模式生效
	signal_update_speed.connect(move_component.owner_update_speed)
	## 对攻击影响,
	signal_update_speed.connect(attack_component.owner_update_speed)

## 初始化展示角色
func ready_show():
	super()
	move_component.disable_component(ComponentNormBase.E_IsEnableFactor.InitType)

## 改变攻击状态攻击
func change_is_attack(value:bool):
	is_attack = value

## 更新移动方向修正(斜面时使用)
func update_move_dir_y_correct(move_dir_y_correct_slope:Vector2):
	#print("更新移动方向:", move_dir)
	move_component.move_dir_y_correct_slope = move_dir_y_correct_slope


## 角色移动y值(本体移动,同时修改检测层面的节点)
func move_y_zombie(move_y:float):
	position.y += move_y
	for n in node2d_detect_in_slope:
		n.position.y -= move_y

## 改变游泳状态,切换动画时0.2秒过度时间停止移动
func change_is_swimming(value:bool):
	is_swimming = value
	move_component.update_move_factor(true, MoveComponent.E_MoveFactor.IsSwimingChange)
	await get_tree().create_timer(0.2).timeout
	move_component.update_move_factor(false, MoveComponent.E_MoveFactor.IsSwimingChange)
	shadow.visible = not value

#region 僵尸受伤、死亡、
## 角色死亡
func character_death():
	if is_vortex_pulling():
		_vortex_death_ground_y = global_position.y
	## 死亡后立即取消漩涡牵引，尸体停在死亡位置，不再跨水陆切换状态。
	_cancel_vortex_pull()
	super()
	hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.Death)
	swim_box_component._on_owner_is_death()
	#attack_component.queue_free()
	## 死亡时隐藏调试用的蓝色矩形
	hide_debug_blue_rect()

## 隐藏调试用的蓝色矩形（DebugBlueRect）
## 只有铁网门、梯子、报纸这三只手上有防具的僵尸才有这个节点
func hide_debug_blue_rect():
	var debug_rect = get_node_or_null("Body/BodyCorrect/DebugBlueRect")
	if debug_rect:
		debug_rect.visible = false

## 僵尸死亡后逐渐透明，最后删除节点
func _fade_and_remove():
	var tween = create_tween()  # 自动创建并绑定Tween节点
	tween.tween_property(self, "modulate:a", 0.0, 1.0)  # 1秒内透明度降为0
	tween.tween_callback(queue_free)  # 动画完成后删除僵尸

## 死亡不消失(海草\TODO:小推车)
func character_death_not_disappear():
	hp_component.Hp_loss_death(false)

## 死亡直接消失
func character_death_disappear():
	is_death = true
	is_can_death_language = false
	hp_component.Hp_loss_death(false)
	queue_free()

## 被小推车碾压
func be_mowered_run(lawn_mover:LawnMover):
	## 取消亡语
	is_can_death_language = false
	## 首先死亡无掉落
	hp_component.Hp_loss_death(false)
	## 禁用移动组件 停止移动
	move_component.disable_component(ComponentNormBase.E_IsEnableFactor.Death)
	## 停止动画
	anim_component.stop_anim()

	var zombie_death_bomb:ZombieDeathBomb = get_node_or_null("Body/ZombieDeathBomb")
	if zombie_death_bomb != null:
		zombie_death_bomb.activate_it()
	else:
		await be_mowered_run_anim_norm(lawn_mover)

	queue_free()



## 被小推车碾压动画(普通)
func be_mowered_run_anim_norm(lawn_mover:LawnMover):
	## 先掉落防具
	hp_component = hp_component as HpComponentZombie
	if hp_component.curr_hp_armor1 != 0:
		hp_stage_change_component.judge_body_change_armor(0, 0, true, true)
	if hp_component.curr_hp_armor2 != 0:
		hp_stage_change_component.judge_body_change_armor(0, 0, true, false)

	## 修改本体掉落物（手和头）
	var all_node_drop :Array[ZombieDropBase] = hp_stage_change_component.get_all_body_change()
	for node_drop in all_node_drop:
		node_drop.visible = false
		node_drop.reparent(self)

	## 身体被压扁
	var tween_be_mowered_run:Tween = create_tween()
	tween_be_mowered_run.set_parallel()
	tween_be_mowered_run.tween_property(body, "rotation_degrees", 90, 0.25)
	tween_be_mowered_run.tween_property(body, "scale", Vector2(0.5, 1), 0.25)

	await tween_be_mowered_run.finished
	body.visible = false

	## 掉落本体掉落物
	for node_drop in all_node_drop:
		node_drop.visible = true
		node_drop.acitvate_it_on_ground(lawn_mover.global_position.x)
		SoundManager.play_character_SFX("limbs_pop")
		await get_tree().create_timer(0.1).timeout


## 角色在泳池中死亡,泳池死亡动画调用
func in_water_death_start():
	var tween = create_tween()
	# 仅移动y轴，在1.5秒内下移200像素
	tween.tween_property(body, "position:y", body.position.y + 80, 2)
	#swim_box_component.in_water_death_start()

## 被水草缠住,
func be_grap_in_pool():
	attack_component.disable_component(ComponentNormBase.E_IsEnableFactor.Death)
	anim_component.stop_anim()
	move_component.update_move_factor(true, MoveComponent.E_MoveFactor.IsDeath)

## 从水草缠绕中释放
func be_free_from_grap():
	attack_component.enable_component(ComponentNormBase.E_IsEnableFactor.Death)
	anim_component.resume_anim()
	move_component.update_move_factor(false, MoveComponent.E_MoveFactor.IsDeath)

## 被水草定住后死亡：恢复行走向前走两步再倒下，但不啃植物
func force_play_death_anim():
	# 恢复移动（之前 be_grap_in_pool 用 IsDeath 锁死了移动）
	move_component.update_move_factor(false, MoveComponent.E_MoveFactor.IsDeath)
	if anim_component is AnimComponentNorm:
		var at: AnimationTree = anim_component.animation_tree
		at.active = true
		var playback = at.get("parameters/StateMachine/playback")
		if playback != null:
			# 先切到 Walk 状态走两步，detect_component 已禁用不会进入 eat
			# is_death=true 会自动触发 Walk→Death 过渡倒下
			playback.travel("Walk")

## 被水草抓取前需要等待稳定的帧数（落地/掉落动画归位），普通僵尸无需等待
func get_grap_delay_frames() -> int:
	return 0

## 被水草抓取前需要额外等待的时间（秒），默认无
func get_grap_delay_time() -> float:
	return 0.0

## 被炸弹炸
## 灰烬动画从角色本体摘出来,本体节点free,灰烬动画播放玩后删除
## is_cherry_bomb:bool = false ：是否灰烬炸弹(非土豆雷)
## element:int ：飘字配色用的伤害元素，默认 Normal（樱桃炸弹/土豆雷等保持不变）
## record_show_only:bool ：统计面板记飘字值。只有秒杀类（樱桃/辣椒/毁灭菇/土豆雷/玉米加农炮）传 true，
##   玉露水球这类「大伤害但一下打不死」的走默认 false，保持记真实掉血。
func be_bomb(attack_value:int, is_cherry_bomb:bool = false, element:int = Global.E_DamageElement.Normal, record_show_only:bool = false):
	is_can_death_language = false
	hp_component.Hp_loss(attack_value, Global.AttackMode.Penetration, false, false, true, element, record_show_only)
	## 如果角色死亡
	if is_death:
		## 在在灰烬动画条件下
		if is_cherry_bomb and (not is_swimming or not curr_be_attack_status != E_BeAttackStatusZombie.IsDownGround):
			charred_component.play_charred_anim()
		queue_free()
	#await get_tree().process_frame
	set_deferred("is_can_death_language", true)

## 被大嘴花吃（秒杀：一口 1800 覆盖所有非巨人僵尸，统计面板记飘字值）
func be_chomper_eat(attack_value:int):
	is_can_death_language = false
	hp_component.Hp_loss(attack_value, Global.AttackMode.Penetration, false, false, true, Global.E_DamageElement.Normal, true)
	if is_death:
		queue_free()
	#await get_tree().process_frame
	set_deferred("is_can_death_language", true)

## 被倭瓜压（秒杀，统计面板记飘字值）
func be_squash(attack_value:int=1800):
	is_can_death_language = false
	hp_component.Hp_loss(attack_value, Global.AttackMode.Penetration, false, false, true, Global.E_DamageElement.Normal, true)
	if is_death:
		queue_free()
	#await get_tree().process_frame
	set_deferred("is_can_death_language", true)

#endregion
## 铁器被吸走
## 非一类防具和非二类防具需重写该函数
func be_magnet_iron():
	match iron_type:
		Global.IronType.IronArmor1:
			hp_component.Hp_loss(hp_component.curr_hp_armor1, Global.AttackMode.Norm, false, false)
		Global.IronType.IronArmor2:
			hp_component.Hp_loss(hp_component.curr_hp_armor2, Global.AttackMode.Norm, false, false)
		Global.IronType.IronItem:
			loss_iron_item()

## 失去铁器道具的影响,对应子类继承重写
func loss_iron_item():
	iron_node.visible = false
	iron_type = Global.IronType.Null

## 被吹走,在空中的僵尸被三叶草吹时调用
func be_blow_away():
	pass


## 僵尸从墓碑出现
func zombie_up_from_tombstone(anim_multiply:float):
	update_speed_factor(0.0, Character000Base.E_Influence_Speed_Factor.HammerZombieSpeed)
	await zombie_up_from_ground(1/anim_multiply)
	## 从地下出来后恢复动画
	update_speed_factor(anim_multiply, Character000Base.E_Influence_Speed_Factor.HammerZombieSpeed)

## 从地下出来
func zombie_up_from_ground(up_time:float = 1.0):
	is_body_up_from_ground = true
	await body.zombie_body_up_from_ground(up_time)
	is_body_up_from_ground = false

## 跳跃被高坚果停止
func jump_be_stop(_plant:Plant000Base):
	pass


#region 黄油
## 黄油糊脸
##[butter_time:float]:黄油糊脸时间
func be_butter(butter_time:float=4):
	if not is_death:
		## 黄油节点
		if not is_instance_valid(butter_splat):
			butter_splat = SceneRegistry.BUTTER_SPLAT.instantiate()
			# 将精灵添加到当前场景中
			add_child(butter_splat)
		butter_splat.visible = true
		butter_splat.global_position = head_node.to_global(Vector2(20, 10))

		## 更新速度
		update_speed_factor(0.0, E_Influence_Speed_Factor.Butter)
		if not is_instance_valid(all_timer[E_TimerType.Butter]):
			all_timer[E_TimerType.Butter] = GlobalUtils.create_new_timer_once(self, _on_butter_timer_timeout)

		all_timer[E_TimerType.Butter].start(butter_time)

## 死亡时停止黄油
func death_stop_butter():
	if is_instance_valid(butter_splat):
		_on_butter_timer_timeout()

## 黄油时间计时器结束
func _on_butter_timer_timeout() -> void:
	update_speed_factor(1.0, E_Influence_Speed_Factor.Butter)
	butter_splat.visible = false
#endregion

#region 僵尸吃大蒜换行
func update_lane_on_eat_garlic():
	SoundManager.play_character_SFX("yuck")
	update_speed_factor(0.0, E_Influence_Speed_Factor.EatGarlic)
	await get_tree().create_timer(0.5, false).timeout
	update_speed_factor(1.0, E_Influence_Speed_Factor.EatGarlic)
	update_lane()


## 换行
func update_lane():
	## 可以换的行索引
	var can_update_zombie_row_i:Array[int] = []
	if lane != 0 and Global.main_game.zombie_manager.all_zombie_rows[lane-1].zombie_row_type == curr_zombie_row_type:
		can_update_zombie_row_i.append(lane-1)
	if lane != Global.main_game.zombie_manager.all_zombie_rows.size()-1 and Global.main_game.zombie_manager.all_zombie_rows[lane+1].zombie_row_type == curr_zombie_row_type:
		can_update_zombie_row_i.append(lane+1)

	var new_lane_i = can_update_zombie_row_i.pick_random()
	lane = new_lane_i
	signal_lane_update.emit()

	## 禁用攻击组件
	attack_component.disable_component(ComponentNormBase.E_IsEnableFactor.Garlic)
	#GlobalUtils.child_node_change_parent(self, Global.main_game.zombie_manager.all_zombie_rows[lane])
	reparent(Global.main_game.zombie_manager.all_zombie_rows[lane])
	var tween:Tween = create_tween()
	tween.tween_property(self, ^"position:y", Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.position.y, 1)
	tween.tween_callback(attack_component.enable_component.bind(ComponentNormBase.E_IsEnableFactor.Garlic))

#endregion


#region 梯子
## 梯子检测到僵尸时,僵尸爬过梯子
func start_climbing_ladder():
	move_component.start_ladder()

#endregion

#region 特殊场景状态
## 小僵尸大麻烦
func update_mini_zombie():
	random_speed_range *= 2
	## 舞王僵尸会改变符号,所有这么写
	scale = Vector2(
		0.5 * sign(scale.x),
		0.5 * sign(scale.y)
	)
	hp_component = hp_component as HpComponentZombie
	hp_component.update_mini_zombie_hp()
	hp_stage_change_component.update_mini_zombie_hp_stage_change()
	hurt_box_component.scale *= 2

#endregion


#region 漩涡牵引（藕花仙子大招聚怪）
## 正在进行的牵引 Tween（null = 没在牵引）
var _vortex_pull_tween: Tween = null
## 下一次允许接受牵引的时刻（`Time.get_ticks_msec`，毫秒）。
## 到位后冷却一下，否则「刚拉到位 → 恢复行走 → 下一帧又落进矩形」会每帧新建一个 Tween。
var _vortex_pull_ready_at: int = 0

## 牵引轨迹参数（同时只允许一条牵引，`is_vortex_pulling()` 已经挡住重入）
## 以 target 为极点的极坐标：半径 `_pull_radius` 线性收到 0，角度同时扫过 `_pull_sweep`
var _pull_target: Vector2 = Vector2.ZERO
var _pull_radius: float = 0.0
var _pull_theta: float = 0.0
var _pull_sweep: float = 0.0
## 本次牵引开始时是否已经实际处于池塘中，用于区分水路僵尸和被拖入水中的陆地僵尸。
var _vortex_pull_started_in_pool := false
## 陆地僵尸被漩涡拖入水后的短暂等待阶段，防止重复触发牵引或溺亡。
const VORTEX_DROWN_SAMPLE_INTERVAL := 0.05
const VORTEX_DROWN_MIN_DEPTH := {
	Global.ZombieType.Z013Zamboni: 48.0,
	Global.ZombieType.Z014Bobsled: 56.0,
	Global.ZombieType.Z023Catapult: 56.0,
	Global.ZombieType.Z024Gargantuar: 64.0,
}

var _is_vortex_drowning := false
var _vortex_pull_duration := 0.0
var _vortex_drown_progress := -1.0
var _vortex_water_entry_position := Vector2.ZERO
var _vortex_inward_target := Vector2.INF
var _vortex_death_ground_y := INF
## 临时调试：牵引期间标出代码实际使用的僵尸根节点位置。

## 是否正在被漩涡牵引
func is_vortex_pulling() -> bool:
	return _vortex_pull_tween != null and _vortex_pull_tween.is_valid()


## 池塘里的僵尸不能被以陆地行为终点的漩涡牵引。
func can_be_vortex_pulled_to_lane(target_lane: int) -> bool:
	match zombie_type:
		Global.ZombieType.Z017Balloon, Global.ZombieType.Z018Digger, \
				Global.ZombieType.Z021Bungi, Global.ZombieType.Z026Boss:
			return false
	if _is_vortex_drowning:
		return false
	if is_instance_valid(hp_component) and hp_component.is_death:
		return false
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return false
	var rows: Array[ZombieRow] = game.zombie_manager.all_zombie_rows
	if target_lane < 0 or target_lane >= rows.size():
		return false
	var target_is_pool := rows[target_lane].zombie_row_type == Global.ZombieRowType.Pool
	return not (curr_zombie_row_type == Global.ZombieRowType.Pool and not target_is_pool)


## 陆地僵尸在漩涡牵引途中第一次真正进入水面时溺亡。
func should_drown_on_vortex_water_entry() -> bool:
	return not _is_vortex_drowning and is_vortex_pulling() and not _vortex_pull_started_in_pool \
		and is_instance_valid(hp_component) and not hp_component.is_death


func get_vortex_drop_ground_y() -> float:
	return global_position.y if is_vortex_pulling() else _vortex_death_ground_y


func is_committed_to_vortex_drowning() -> bool:
	return _is_vortex_drowning or _vortex_drown_progress >= 0.0


func drown_from_vortex() -> void:
	if _is_vortex_drowning or not is_instance_valid(hp_component) or hp_component.is_death:
		return
	_is_vortex_drowning = true
	## 碰到水面后立即停止螺旋、攻击和行走，但先保留僵尸约 0.3 秒。
	_cancel_vortex_pull()
	if is_instance_valid(attack_component):
		attack_component.disable_component(ComponentNormBase.E_IsEnableFactor.Death)
	if is_instance_valid(move_component):
		move_component.update_move_factor(true, MoveComponent.E_MoveFactor.IsDeath)
	## process_always 设为 false：游戏暂停时冻结溺水倒计时，恢复后再继续。
	await get_tree().create_timer(0.3, false).timeout
	if not is_inside_tree() or is_queued_for_deletion():
		return
	## 消失时在当前落水位置播放一次水花。
	var splash_parent := get_parent() as Node2D
	if is_instance_valid(splash_parent):
		var splash := SceneRegistry.SPLASH.instantiate() as Node2D
		splash.position = splash_parent.to_local(global_position)
		splash_parent.add_child.call_deferred(splash)
	## 环境溺亡：不掉落、不飘伤害数字，也不计入植物最终伤害统计。
	is_can_death_language = false
	hp_component.Hp_loss_death(false, false, true)
	queue_free()

## 被漩涡沿着**螺旋线**卷向 target（= 漩涡的几何中心）。
##
## 🔴 一旦开始就**一定走完全程**，中途漩涡消失、僵尸出圈都不打断。
##    否则僵尸会停在两行之间（y 只走了一半），而 `lane` 字段还是原来那一行 ——
##    射手按行找目标、投手按行抛投全都对不上，这只僵尸就等于卡死了。
##
## [target] 目标点：漩涡生成时记下的几何中心，**固定不动**，所以漩涡没了照样有终点
## [speed] 牵引速度 px/s。⚠️ 这是**径向**速度（离中心近了多少），不是沿线速度，
##         所以加圈数不会让「吸进去」变慢，只是轨迹绕得更开。
## [stop_distance] 离目标多近就不启动（防止在中心微抖时反复起 Tween）
## [swirl_turns] 绕中心转几圈再沉进去。0 = 直线（旧行为）
## [swirl_dir] +1 = 顺时针，-1 = 逆时针，由漩涡的 `spin_period` 推出来
## [target_lane] 卷到位之后算哪一行（= 漩涡几何中心所在行）。-1 = 不改行
func be_vortex_pulled(target: Vector2, speed: float, stop_distance: float = 6.0,
		swirl_turns: float = 0.0, swirl_dir: float = -1.0, target_lane: int = -1) -> void:
	if speed <= 0.0 or _is_vortex_drowning or is_vortex_pulling():
		return
	if Time.get_ticks_msec() < _vortex_pull_ready_at:
		return
	if is_instance_valid(hp_component) and hp_component.is_death:
		return
	if not can_be_vortex_pulled_to_lane(target_lane):
		return
	## 以牵引开始时真正所在的 ZombieRow 判断水陆，避免旧的游泳状态误判。
	var start_row := get_parent() as ZombieRow
	_vortex_pull_started_in_pool = is_instance_valid(start_row) \
		and start_row.zombie_row_type == Global.ZombieRowType.Pool
	## 陆地僵尸被吸向水行时会在脚底接触水域后溺亡，不提前换到水行父节点。
	## 提前 reparent 会改变显示层级，造成身体尚在陆地时就被水面遮挡。
	var land_to_pool_drown := false
	var game: MainGameManager = Global.main_game
	if not _vortex_pull_started_in_pool and is_instance_valid(game) and game.zombie_manager != null:
		var rows: Array[ZombieRow] = game.zombie_manager.all_zombie_rows
		if target_lane >= 0 and target_lane < rows.size():
			land_to_pool_drown = rows[target_lane].zombie_row_type == Global.ZombieRowType.Pool
	## 以中心为极点取初始极坐标
	var pull_target := _vortex_get_lane_ground_target(target, target_lane)
	var to_center: Vector2 = global_position - pull_target
	var r0: float = to_center.length()
	if r0 <= stop_distance and not land_to_pool_drown:
		## 已经进入中心停止半径的僵尸也必须精确归位。
		## 否则不同角度靠近的僵尸会各自保留最后几像素的纵向余量。
		_vortex_set_lane(target_lane)
		global_position = pull_target
		return
	## 先改身份再开始挪：位置一动，行号就必须跟着走（详见 _vortex_set_lane）
	if not land_to_pool_drown:
		_vortex_set_lane(target_lane)
	_pull_target = pull_target
	_pull_radius = r0
	_pull_theta = to_center.angle()
	_pull_sweep = swirl_dir * TAU * swirl_turns
	## 牵引期间停掉自身行走：位置交给 Tween 独占，
	## 否则「被水推」和「自己走」每帧互相抵消，落点会偏
	move_component.update_move_factor(true, MoveComponent.E_MoveFactor.IsVortexPull)
	_vortex_pull_duration = maxf(r0 / speed, 0.01)
	_vortex_drown_progress = -1.0
	_vortex_inward_target = Vector2.INF
	_vortex_pull_tween = create_tween()
	_vortex_pull_tween.tween_method(_vortex_pull_step, 0.0, 1.0, _vortex_pull_duration)
	_vortex_pull_tween.finished.connect(_on_vortex_pull_finished)


## 牵引把它拖到别的行时，把**身份**一起改过去（视觉位置不动）
##
## 🔴 只挪位置、不改 lane，会出两种怪事（都实测踩到过）：
##    · **水球弹射隔行乱跳**：`_find_target()` 按 `abs(lane - anchor) <= bounce_lane_range`
##      选目标。僵尸视觉上挤在第 3 行，lane 却还写着第 2 行 —— 球打完它就把自己搬到
##      "第 2 行"，下一跳自然够得着第 1 行，看起来就是「借它的头顶蹦过去」。
##    · **植物无视僵尸**：射手/投手的检测组件要求 `owner.lane == enemy.lane`，
##      第 3 行的莲藕永远看不见这只"第 2 行"的僵尸。
##
## 父节点（行容器 ZombieRow）也要一起搬：行容器的 `z_index = row*50+30`，
## 僵尸靠父节点排序，不搬就在新行里按旧行的层级插队。吃大蒜换行走的就是同一套。
##
## 把漩涡的视觉中心换算成目标行真正的落脚高度。
## 平地/泳池使用该行出生标记的 Y；屋顶额外叠加当前 X 对应的坡度。
func _vortex_get_lane_ground_target(target: Vector2, target_lane: int) -> Vector2:
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return target
	var rows: Array[ZombieRow] = game.zombie_manager.all_zombie_rows
	if target_lane < 0 or target_lane >= rows.size():
		return target
	var target_row := rows[target_lane]
	if not is_instance_valid(target_row) or not is_instance_valid(target_row.zombie_create_position):
		return target
	var ground_y := target_row.zombie_create_position.global_position.y
	if is_instance_valid(game.main_game_slope):
		ground_y += game.main_game_slope.get_all_slope_y(target.x)
	return Vector2(target.x, ground_y)


func _vortex_set_lane(new_lane: int) -> void:
	if new_lane < 0 or new_lane == lane:
		return
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return
	var rows: Array[ZombieRow] = game.zombie_manager.all_zombie_rows
	if new_lane >= rows.size():
		return
	lane = new_lane
	## manager 监听这个信号，把僵尸从 `all_zombies_2d[旧行]` 搬到 `[新行]`
	signal_lane_update.emit()
	reparent(rows[new_lane])

## 牵引插值：位置用**绝对写入**，把 MoveComponent 的增量位移彻底盖掉
func _vortex_pull_step(k: float) -> void:
	if is_instance_valid(hp_component) and hp_component.is_death:
		return
	## 只牵引仍然存活的僵尸；死亡回调会立即终止 Tween。
	var previous_position := global_position
	global_position = _vortex_pull_position(k)
	if not should_drown_on_vortex_water_entry():
		return
	if _vortex_drown_progress >= 0.0:
		if k >= _vortex_drown_progress:
			global_position = _vortex_pull_position(_vortex_drown_progress)
			_finish_vortex_drown_approach()
		return
	var water := _find_vortex_water_box(global_position)
	if water == null:
		return
	_vortex_water_entry_position = global_position
	_vortex_drown_progress = _pick_vortex_drown_progress(k, previous_position, water)
	if _vortex_drown_progress <= k:
		_finish_vortex_drown_approach()


func _finish_vortex_drown_approach() -> void:
	if not _is_vortex_position_in_water(global_position):
		global_position = _vortex_water_entry_position
		drown_from_vortex()
		return
	if not _vortex_inward_target.is_finite() or not _is_vortex_position_in_water(_vortex_inward_target):
		drown_from_vortex()
		return
	var radius_at_stop := _pull_radius * (1.0 - _vortex_drown_progress)
	var speed := Vector2(_pull_radius, radius_at_stop * _pull_sweep).length() / _vortex_pull_duration
	var distance := global_position.distance_to(_vortex_inward_target)
	if is_zero_approx(distance) or is_zero_approx(speed):
		drown_from_vortex()
		return
	_vortex_pull_tween.kill()
	_vortex_pull_tween = create_tween()
	_vortex_pull_tween.tween_property(self, "global_position", _vortex_inward_target, distance / speed)
	_vortex_pull_tween.tween_callback(drown_from_vortex)


func _pick_vortex_drown_progress(k: float, previous_position: Vector2, water: CollisionShape2D) -> float:
	var half_size := (water.shape as RectangleShape2D).size * 0.5
	var previous_y := water.to_local(previous_position).y
	var entry_y := water.to_local(global_position).y
	# For a side entry, measure from the nearer horizontal edge.
	var from_top := previous_y < -half_size.y or (previous_y <= half_size.y and entry_y <= 0.0)
	var vertical_scale := water.global_transform.y.length()
	var min_depth: float = VORTEX_DROWN_MIN_DEPTH.get(zombie_type, 0.0)
	var candidates: Array[float] = []
	var deepest_progress := k
	var deepest_depth := -1.0
	var sample_count := clampi(ceili((1.0 - k) * _vortex_pull_duration / VORTEX_DROWN_SAMPLE_INTERVAL), 1, 48)
	for i in range(sample_count + 1):
		var progress := lerpf(k, 1.0, float(i) / sample_count)
		var point := water.to_local(_vortex_pull_position(progress))
		if absf(point.x) > half_size.x or absf(point.y) > half_size.y:
			break
		var depth := (half_size.y + (point.y if from_top else -point.y)) * vertical_scale
		if depth >= min_depth:
			candidates.append(progress)
		if depth > deepest_depth:
			deepest_depth = depth
			deepest_progress = progress
	if candidates.is_empty():
		if min_depth > 0.0 and vertical_scale > 0.0:
			var point := water.to_local(_vortex_pull_position(deepest_progress))
			var depth_local := minf(min_depth / vertical_scale, half_size.y * 2.0)
			point.y = (-half_size.y + depth_local) if from_top else (half_size.y - depth_local)
			_vortex_inward_target = water.to_global(point)
		return deepest_progress
	return candidates.pick_random()


func _is_vortex_position_in_water(point: Vector2) -> bool:
	return _find_vortex_water_box(point) != null


func _find_vortex_water_box(point: Vector2) -> CollisionShape2D:
	for area in get_tree().get_nodes_in_group("pvz_water_collision_areas"):
		for child in area.get_children():
			var collision := child as CollisionShape2D
			if collision == null or collision.disabled or not collision.shape is RectangleShape2D:
				continue
			var half_size := (collision.shape as RectangleShape2D).size * 0.5
			var root := collision.to_local(point)
			if absf(root.x) <= half_size.x and absf(root.y) <= half_size.y:
				return collision
	return null


func _cancel_vortex_pull() -> void:
	var tween_to_kill := _vortex_pull_tween
	_vortex_pull_tween = null
	if tween_to_kill != null and tween_to_kill.is_valid():
		tween_to_kill.kill()
	if is_instance_valid(move_component):
		move_component.update_move_factor(false, MoveComponent.E_MoveFactor.IsVortexPull)

## k = 0 → 起点，k = 1 → 正好落在中心。半径线性收，角度按圈数扫。
##
## 🔴 屏幕坐标 y 轴向下，所以 `angle()` 的角度**递减**才是视觉上的逆时针；
##    漩涡的 `spin_period` 为负（逆时针）时传 `swirl_dir = -1`，两者才对得上。
func _vortex_pull_position(k: float) -> Vector2:
	var r: float = _pull_radius * (1.0 - k)
	var th: float = _pull_theta + _pull_sweep * k
	return _pull_target + Vector2(cos(th), sin(th)) * r

func _on_vortex_pull_finished() -> void:
	_vortex_pull_tween = null
	## Tween 的最后一次采样可能留下微小浮点余量；结束时统一写入固定中心，
	## 保证同时吸入的所有活僵尸处于完全相同的目标行高度。
	if (not is_instance_valid(hp_component) or not hp_component.is_death) \
			and not is_queued_for_deletion() and _pull_target.is_finite():
		global_position = _pull_target
	## 0.4 秒冷却：留一点「在漩涡中心挣扎」的余量，不是硬钉在一点上
	_vortex_pull_ready_at = Time.get_ticks_msec() + 400
	if is_instance_valid(move_component):
		move_component.update_move_factor(false, MoveComponent.E_MoveFactor.IsVortexPull)

#endregion
