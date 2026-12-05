extends Node
class_name ZombieManager

## 电传导链跳电时在两具僵尸之间播放的长电弧
const ELECTRIC_CHAIN_ARC_SCENE := preload("res://scenes/fx/electric_chain_arc.tscn")

## 电火点爆的博士机甲爆炸特效
const ELECTRIC_DETONATE_EXPLOSION_SCENE := preload("res://scenes/fx/electric_detonate_explosion.tscn")

@onready var main_game: MainGameManager = $"../.."
## 最后一波僵尸每秒检测是否有僵尸离开当前视野
@onready var check_zombie_end_wave_timer: Timer = $CheckZombieEndWaveTimer
## 管理器
@onready var zombie_wave_manager: ZombieWaveManager = $ZombieWaveManager
@onready var zombie_show_in_start: ZombieShowInStart = $ZombieShowInStart
@onready var hammer_zombie_manager: HammerZombieManager = $HammerZombieManager
## 僵尸数量label
@onready var label_zombie_sum: Label = %LabelZombieSum
## 所有僵尸根节点
@onready var zombies_root: Node2D = %ZombiesRoot

#region 僵尸管理器参数
## 刷怪类型
var is_bungi = false
var zombie_refresh_types = []

## 出怪模式
var monster_mode:ResourceLevelData.E_MonsterMode = ResourceLevelData.E_MonsterMode.Norm
## 是否为僵尸快跑模式
var is_mini_zombie := false
## 是否为我是僵尸模式
var is_zombie_mode:=false
#endregion

#region 多轮游戏
## 多轮游戏最后一波计时器
var multi_round_end_wave_timer:Timer
## 多轮游戏最后一波时长
var multi_round_end_wave_time :float = 49

#endregion

var curr_zombie_num:int = 0:
	set(v):
		curr_zombie_num=v
		label_zombie_sum.text = "当前僵尸数量：" + str(curr_zombie_num)
		signal_curr_zombie_num_change.emit(v)

## 是否为最后一波,最后一波时，僵尸数量为0后结束游戏
var is_end_wave := false
## 被魅惑僵尸列表
var all_zombies_be_hypno:Array[Zombie000Base] = []
## 僵尸可以存在的x坐标范围,超出该范围,每波刷新时删除,最后一波时每秒删除检查删除
var zombie_range_pos_x:=Vector2(-300, 1000)
## 所有僵尸列表,用于每波清除在地图外的僵尸(矿工,魅惑等僵尸)
var all_zombies_1d:Array[Zombie000Base]

## 所有僵尸行
var all_zombie_rows:Array[ZombieRow] = []
## 冰道,按行保存每行的冰道
var all_ice_roads:Array[Array] = []
## 按行保存僵尸，用于保存僵尸列表的列表,僵尸被魅惑后从该列表中删除
var all_zombies_2d:Array[Array]

## 是否被冻结，用于管理冰消珊瑚
var is_ice:bool
var ice_timer:Timer

signal signal_curr_zombie_num_change(num:int)

func _ready():
	## 注册事件总线
	EventBus.subscribe("ice_all_zombie", ice_all_zombie)
	## 火爆辣椒销毁道具[冰道和梯子]
	EventBus.subscribe("jalapeno_bomb_item_lane", jalapeno_bomb_item_lane)
	EventBus.subscribe("jalapeno_bomb_lane_zombie", jalapeno_bomb_lane_zombie)
	EventBus.subscribe("blover_blow_away_in_sky_zombie", blover_blow_away_in_sky_zombie)
	EventBus.subscribe("blover_spread_element_attachment", blover_spread_element_attachment)
	## 非刷怪模式最后一波僵尸
	EventBus.subscribe("end_wave_zombie", func():is_end_wave=true)
	EventBus.subscribe("test_death_all_zombie", death_all_zombie)

	## 初始化僵尸和行列表
	for zombie_row_i in zombies_root.get_child_count():
		var zombie_row :CanvasItem= zombies_root.get_child(zombie_row_i)
		zombie_row.z_index = zombie_row_i * 50 + 30

		all_zombie_rows.append(zombie_row)
		var row_ice_roads:Array[IceRoad] = []
		all_ice_roads.append(row_ice_roads)

		var row_zombies:Array[Zombie000Base] = []
		all_zombies_2d.append(row_zombies)

## 初始僵尸管理器
func init_zombie_manager(game_para:ResourceLevelData):
	# 在关卡初始化时准备机甲和动画，开战时只把博士加入场景。
	if game_para.doctor_battle:
		var doctor_scene: PackedScene = load("res://scenes/character/zombie_boss/zombie_boss_001_doctor.tscn")
		_prepared_doctor = doctor_scene.instantiate() as ZB001Doctor
	## 出怪模式
	monster_mode = game_para.monster_mode
	## 是否为僵尸快跑模式
	is_mini_zombie = game_para.is_mini_zombie
	## 是否为我是僵尸模式
	is_zombie_mode = game_para.is_zombie_mode
	match monster_mode:
		## 没有僵尸刷新,直接启动最后一波僵尸检查计时器
		ResourceLevelData.E_MonsterMode.Null:
			if not game_para.doctor_battle:
				check_zombie_end_wave_timer.start()

		ResourceLevelData.E_MonsterMode.Norm:
			## 如果游戏是多轮游戏
			if game_para.game_round != 1:
				update_multi_round_zombie_refresh_types(main_game.curr_game_round, main_game.game_para.game_sences)
			else:
				## 刷怪类型
				is_bungi = game_para.is_bungi
				zombie_refresh_types = game_para.zombie_refresh_types

			zombie_wave_manager.init_zombie_wave_manager(game_para)
			## 波次刷新时判断是否为最后一波，删除多余魅惑僵尸
			zombie_wave_manager.signal_wave_refresh.connect(wave_refresh)
			## 僵尸数量改变时，剩余僵尸为0触发提前刷新
			signal_curr_zombie_num_change.connect(zombie_wave_manager.zombie_wave_refresh_manager.judge_total_refresh)

		ResourceLevelData.E_MonsterMode.HammerZombie:
			hammer_zombie_manager.init_hammer_zombie_manager(game_para)
			## 波次刷新时判断是否为最后一波，删除多余魅惑僵尸
			hammer_zombie_manager.signal_wave_refresh.connect(wave_refresh)

## 开始第一波
var doctor: ZB001Doctor
var _prepared_doctor: ZB001Doctor

func _exit_tree() -> void:
	if is_instance_valid(_prepared_doctor):
		_prepared_doctor.free()


func start_game():
	if main_game.game_para.doctor_battle:
		if not is_instance_valid(_prepared_doctor):
			return
		doctor = _prepared_doctor
		_prepared_doctor = null
		doctor.z_index = 4000
		doctor.signal_trophy_requested.connect(main_game.create_trophy, CONNECT_ONE_SHOT)
		main_game.add_child(doctor)
		main_game.level_info.get_node("BossHpProgressBar").bind_boss(doctor)
		return
	match monster_mode:
		ResourceLevelData.E_MonsterMode.Null:
			return

		ResourceLevelData.E_MonsterMode.Norm:
			## 10秒后开始刷新僵尸
			await get_tree().create_timer(10).timeout
			zombie_wave_manager.start_first_wave()

		ResourceLevelData.E_MonsterMode.HammerZombie:
			await get_tree().create_timer(2).timeout
			hammer_zombie_manager.start_first_wave()

#region 生成僵尸
## 生成一个正常出战僵尸，所有出战僵尸都要从这里生成
func create_norm_zombie(
	zombie_type:Global.ZombieType,	## 僵尸类型
	zombie_parent:Node,				## 僵尸父节点
	zombie_init_para:Dictionary,			## 僵尸初始化参数
	global_pos:Vector2=Vector2.ZERO,
	init_zombie_special:Callable = Callable()		## 初始化僵尸特殊属性
) -> Zombie000Base:
	var zombie:Zombie000Base = Global.get_zombie_info(zombie_type, Global.ZombieInfoAttribute.ZombieScenes).instantiate()
	zombie_init_para[Zombie000Base.E_ZInitAttr.IsMiniZombie] = is_mini_zombie
	zombie_init_para[Zombie000Base.E_ZInitAttr.IsZombieMode] = is_zombie_mode

	zombie.init_zombie(zombie_init_para)
	if not init_zombie_special.is_null():
		init_zombie_special.call(zombie)
	zombie.position = global_pos - zombie_parent.global_position
	zombie_parent.add_child(zombie)

	## 只要创建僵尸，都要连接这两个信号
	zombie.signal_character_death.connect(_on_zombie_dead.bind(zombie))
	zombie.signal_character_be_hypno.connect(_on_zombie_hypno.bind(zombie))
	zombie.signal_lane_update.connect(zombie_update_lane.bind(zombie, zombie.lane))

	all_zombies_2d[zombie.lane].append(zombie)
	all_zombies_1d.append(zombie)

	curr_zombie_num += 1

	return zombie

#endregion

#region 僵尸死亡 魅惑信号 波次刷新 多轮游戏
#region 魅惑 死亡
## 僵尸被魅惑发射信号
func _on_zombie_hypno(zombie:Zombie000Base):
	## 出战僵尸保存列表删除该僵尸
	curr_zombie_num -= 1
	all_zombies_2d[zombie.lane].erase(zombie)
	## 掉血信号
	zombie.signal_zombie_hp_loss.emit(zombie.hp_component.get_all_hp(), zombie.curr_wave)
	var conns = zombie.signal_zombie_hp_loss.get_connections()
	for conn in conns:
		zombie.signal_zombie_hp_loss.disconnect(conn.callable)
	all_zombies_be_hypno.append(zombie)

## 僵尸发射死亡信号后调用函数
func _on_zombie_dead(zombie: Zombie000Base) -> void:
	all_zombies_1d.erase(zombie)
	if zombie.is_hypno:
		all_zombies_be_hypno.erase(zombie)
	else:
		curr_zombie_num -= 1
		all_zombies_2d[zombie.lane].erase(zombie)

		## 如果到了最后一波刷新,且僵尸全部死亡
		## ⚠️ 还要确认场上没有活着的僵王：手动召唤的僵王不计入 curr_zombie_num，
		## 普通僵尸清空时它可能还站着，这时不能算关卡打完 —— 奖杯留给它当"最后一只"。
		if is_end_wave and curr_zombie_num == 0 and not _has_alive_boss():
			EventBus.push_event("create_trophy", [zombie.global_position])
			if is_instance_valid(multi_round_end_wave_timer):
				multi_round_end_wave_timer.stop()

## 场上是否还有活着的僵王（含博士关自带那只）。
## 僵王不进 curr_zombie_num，所以这张表要单独查。
## 正在死亡演出中的（is_death）不再算活着：那一刻它已经死了，
## 奖杯该由它自己（关键帧 request_trophy）或最后一只普通僵尸发。
func _has_alive_boss() -> bool:
	if not is_instance_valid(Global.main_game):
		return false
	## 博士关：僵王会换阶段、会复活，不能按 is_death 判 —— 场上还有僵王节点就算没打完。
	var is_doctor_battle: bool = Global.main_game.game_para.doctor_battle
	for node: Node in Global.main_game.find_children("*", "", true, false):
		if node is ZB000Base:
			if is_doctor_battle:
				return true
			if not node.is_death and not node.is_queued_for_deletion():
				return true
	return false

## 调试用：秒杀场上所有普通僵尸（含被魅惑的，它们在 all_zombies_1d 里但不在 all_zombies_2d）。
## 🔴 必须遍历副本：character_death_disappear() 会发 signal_character_death，
##    _on_zombie_dead 里当场把僵尸从 all_zombies_1d / all_zombies_2d 里 erase 掉，
##    直接遍历原数组会漏人甚至越界。
## 僵王不是 Zombie000Base、也不进 all_zombies_1d，由 main_game_manager 那边单独收。
func kill_all_zombies_debug() -> void:
	for zombie in all_zombies_1d.duplicate():
		if not is_instance_valid(zombie) or zombie.is_queued_for_deletion():
			continue
		## 已经在死亡演出里的跳过：再调一次会重复发 signal_character_death，
		## curr_zombie_num 会被多减一次，波次结算提前。
		if zombie.is_death:
			continue
		zombie.character_death_disappear()
#endregion

#region 波次刷新
func wave_refresh(curr_is_end_wave:bool):
	is_end_wave = curr_is_end_wave
	set_zombie_death_over_view()
	if is_end_wave:
		check_zombie_end_wave_timer.start()
		print("最后一波僵尸检测是否有离开当前视野的僵尸")
		## 多轮游戏计时器启动
		multi_round_end_wave_timer_start()

### 删除移动超出视野的僵尸,每次刷新僵尸调用
func set_zombie_death_over_view():
	for z:Zombie000Base in all_zombies_1d:
		# 检查是否在屏幕外
		if z.global_position.x > zombie_range_pos_x.y or z.global_position.x < zombie_range_pos_x.x:
			#all_zombies_be_hypno.erase(z)
			z.character_death_disappear()
	#print("删除离开当前视野的僵尸，目前还剩的僵尸：", all_zombies_1d)
#endregion

#region 多轮游戏
#region 触发
## 多轮游戏 非最后一轮 最后一波 计时器
func multi_round_end_wave_timer_start():
	if not is_instance_valid(multi_round_end_wave_timer):
		multi_round_end_wave_timer = Timer.new()
		multi_round_end_wave_timer.wait_time = multi_round_end_wave_time
		multi_round_end_wave_timer.one_shot = true
		multi_round_end_wave_timer.autostart = false
		multi_round_end_wave_timer.timeout.connect(_on_trigger_start_next_round_game)
		add_child(multi_round_end_wave_timer)
	multi_round_end_wave_timer.start()
	print("多轮游戏波次后一波计时器启动")

## 触发开始下一轮game
func _on_trigger_start_next_round_game():
	EventBus.push_event("start_next_round_game")
	multi_round_end_wave_timer.stop()
#endregion

#region 开始下一轮游戏
## 僵尸管理器更新
func start_next_game_zombie_mananger_update():
	is_end_wave = false
	match monster_mode:
		ResourceLevelData.E_MonsterMode.Norm:
			check_zombie_end_wave_timer.stop()
			## 更新当前轮次的出怪列表
			update_multi_round_zombie_refresh_types(main_game.curr_game_round, main_game.game_para.game_sences)
			zombie_wave_manager.start_next_game_zombie_wave_mananger_update()

	## 我是僵尸模式删除所有的僵尸
	if is_zombie_mode:
		for i in range(all_zombies_1d.size()-1,-1,-1):
			var zombie:Zombie000Base = all_zombies_1d[i]
			zombie.character_death_disappear()

#endregion


#region 多轮(无尽)出怪
## 多轮出怪获取出怪列表
func update_multi_round_zombie_refresh_types(curr_round:int, game_sences:Global.MainScenes) -> void:
	## 清空数据
	is_bungi = false
	zombie_refresh_types.clear()
	# 第一次选卡 (curr_round == 1) 的 “固定三种”：普僵 + 路障 + 铁桶
	if curr_round == 1:
		zombie_refresh_types.append(Global.ZombieType.Z001Norm)
		zombie_refresh_types.append(Global.ZombieType.Z003Cone)
		zombie_refresh_types.append(Global.ZombieType.Z005Bucket)
	else:
		var whitelist_refresh_zombie_types_copy = Global.whitelist_refresh_zombie_types_with_zombie_row_type[Global.ZombieRowTypewithMainScenesMap[game_sences]].duplicate(true)
		zombie_refresh_types.append(Global.ZombieType.Z001Norm)
		whitelist_refresh_zombie_types_copy.erase(Global.ZombieType.Z001Norm)
		# 第二种：80% 路障 (Cone)，20% 报纸 (Paper)
		var prob = randf()
		if prob < 0.8:
			zombie_refresh_types.append(Global.ZombieType.Z003Cone)
			whitelist_refresh_zombie_types_copy.erase(Global.ZombieType.Z003Cone)
		else:
			zombie_refresh_types.append(Global.ZombieType.Z006Paper)
			whitelist_refresh_zombie_types_copy.erase(Global.ZombieType.Z006Paper)
		## 第二轮之后可能刷新僵尸(min(轮次*2,8)+2)个
		for i in range(min(curr_round * 2, 8)):
			var zombie_type_choose = whitelist_refresh_zombie_types_copy.pick_random()
			zombie_refresh_types.append(zombie_type_choose)
			whitelist_refresh_zombie_types_copy.erase(zombie_type_choose)

			if zombie_type_choose == Global.ZombieType.Z021Bungi:
				print("warning: 出怪刷新列表禁止使用 Z021Bungi ,已修改为选择 is_bungi 参数")
				is_bungi = true
				zombie_refresh_types.erase(zombie_type_choose)

			if whitelist_refresh_zombie_types_copy.is_empty():
				break

	print("当前轮次", curr_round,"可能刷新的僵尸类型有:")
	for zombie_type in zombie_refresh_types:
		print(Global.get_zombie_info(zombie_type, Global.ZombieInfoAttribute.ZombieName))
	if is_bungi:
		print(Global.get_zombie_info(Global.ZombieType.Z021Bungi, Global.ZombieInfoAttribute.ZombieName))


#endregion


#endregion
#endregion

#region 生成关卡前展示僵尸
func create_prepare_show_zombies():
	zombie_show_in_start.create_prepare_show_zombies()

func delete_prepare_show_zombies():
	zombie_show_in_start.delete_prepare_show_zombies()
#endregion

#region 植物调用相关，寒冰菇\火爆辣椒\三叶草
## 冰冻所有僵尸
func ice_all_zombie(time_ice:float, time_decelerate: float):
	if is_instance_valid(doctor):
		doctor.be_ice_freeze(time_ice, time_decelerate)
	## 冰消珊瑚
	is_ice = true
	start_ice_timer(time_ice)
	for zombie_row:Array in all_zombies_2d:
		if zombie_row.is_empty():
			continue
		for zombie:Zombie000Base in zombie_row:
			## 20 点冰冻伤害所有僵尸都吃；
			## 冻不冻得住、减不减速由各僵尸的 be_ice_freeze() 自己决定：
			##   气球 / 钻地矿工 → 不冻结，吃伤害 + 减速
			##   冰车 / 雪橇车   → 只吃伤害，不冻结也不减速
			zombie.be_ice_freeze(time_ice, time_decelerate)

func start_ice_timer(wait_time:float):
	if not is_instance_valid(ice_timer):
		ice_timer = Timer.new()
		ice_timer.one_shot = true
		ice_timer.timeout.connect(_on_ice_timer_timeout)
		add_child(ice_timer)
	ice_timer.start(wait_time)

func _on_ice_timer_timeout():
	if is_ice == false:
		push_error("冰消珊瑚计时器有误，is_ice应该为true")
	is_ice = false




func jalapeno_bomb_item_lane(lane:int):
	## 冰道
	for i in range(all_ice_roads[lane].size()-1, -1, -1):
		var ice_road:IceRoad = all_ice_roads[lane][i]
		ice_road.ice_road_disappear()

## 火爆辣椒爆炸整行僵尸
func jalapeno_bomb_lane_zombie(lane:int):
	if is_instance_valid(doctor):
		doctor.be_jalapeno(1800)
	#print(all_zombies_2d[lane])
	for i in range(all_zombies_2d[lane].size()-1,-1,-1) :
		if is_instance_valid(all_zombies_2d[lane][i]):
			var zombie:Zombie000Base = all_zombies_2d[lane][i]
			## 辣椒是火属性：先烘干湿身、解掉冰，再挂灼烧，最后才炸
			zombie.be_burn(3.0)
			## 飘字按火系配色（红），只是配色，伤害模式仍是穿透不变
			## 最后一个 true = 秒杀类：统计面板记飘字那个数（不是真实掉血）
			zombie.be_bomb(1800, true, Global.E_DamageElement.Fire, true)

## 三叶草吹走空中僵尸
## 🔴 这个函数现在是**幂等**的：三叶草从 0.833s 起每帧都会调一次，
## 所以必须靠僵尸身上的 `is_blown_away_by_blover` 去重 ——
## 否则同一只气球会被反复 be_blow_away()，每帧叠一层"飞走"Tween（越叠越快，且回调重复触发）。
func blover_blow_away_in_sky_zombie(_blover_pos: Vector2 = Vector2.ZERO):
	for zombie_row:Array in all_zombies_2d:
		if zombie_row.is_empty():
			continue
		for i in range(zombie_row.size()-1, -1, -1):
			var zombie:Zombie000Base = zombie_row[i]
			if not is_instance_valid(zombie):
				continue
			if zombie.curr_be_attack_status != Zombie000Base.E_BeAttackStatusZombie.IsSky:
				continue
			if zombie.is_blown_away_by_blover:
				continue
			zombie.is_blown_away_by_blover = true
			zombie.be_blow_away()

## 三叶草扩散元素附着（仅水、火）：每个附着僵尸往右最多240像素（约3格），
## 遇到下一个附着水火元素的僵尸就截止（像墙），电麻痹不参与扩散
func blover_spread_element_attachment():
	const SPREAD_DISTANCE := 240.0
	## 先拍快照：按行收集当前带水/带火的僵尸
	var element_sources_by_row: Dictionary = {}
	var element_zombies: Array[Zombie000Base] = []
	for zombie: Zombie000Base in all_zombies_1d:
		if not is_instance_valid(zombie):
			continue
		var wet_time := 0.0
		var burn_time := 0.0
		if zombie.is_wet():
			wet_time = zombie.get_wet_remaining()
		if zombie.is_burn():
			burn_time = zombie.get_burn_remaining()
		if wet_time <= 0.0 and burn_time <= 0.0:
			continue
		if not element_sources_by_row.has(zombie.lane):
			element_sources_by_row[zombie.lane] = []
		element_sources_by_row[zombie.lane].append({
			"zombie": zombie,
			"wet": wet_time,
			"burn": burn_time,
			"x": zombie.global_position.x,
		})
		element_zombies.append(zombie)

	## 每个源只吹到“下一个附着僵尸”为止，碰墙即停
	for row_sources: Array in element_sources_by_row.values():
		row_sources.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["x"] < b["x"])
		for i in range(row_sources.size()):
			var source: Dictionary = row_sources[i]
			var source_zombie: Zombie000Base = source["zombie"]
			var wall_x: float = source["x"] + SPREAD_DISTANCE
			if i + 1 < row_sources.size():
				wall_x = minf(wall_x, row_sources[i + 1]["x"])
			for target: Zombie000Base in all_zombies_1d:
				if not is_instance_valid(target):
					continue
				if target.lane != source_zombie.lane:
					continue
				if target.global_position.x <= source["x"] or target.global_position.x > wall_x:
					continue
				## 快照里已有的附着僵尸是“墙”，不接收扩散
				if target in element_zombies:
					continue
				if source["wet"] > 0.0:
					target.be_wet(source["wet"])
				if source["burn"] > 0.0:
					target.be_burn(source["burn"])

## 电传导链：命中湿身僵尸后，每0.2秒随机跳一次，跳数由调用方决定（默认5次），只传湿身僵尸
## 「刚电过的那一撮」按滑动窗口加权：只记最近一跳的参与者（落点 + 该跳 AOE 扫到的这一小撮）。
## 它们是**优先级靠后**而不是被排除 —— 外面还有别的湿身僵尸就先往外跳；
## 实在找不到能跳的了，才回到这一撮内部继续传。更早的那批不记，天然可以绕回来。
## max_chain_times：电豌豆 3 跳（削弱过）、脉冲黄桃仍 5 跳
func conduct_electric_chain(start_enemy: Character000Base, attack_value: int, paralyze_time: float, sfx_pitch: float = 5.0, sfx_volume: float = 2.5, already_electrified: Array = [], max_chain_times: int = 5) -> void:
	const CHAIN_RADIUS := 140.0
	const CHAIN_DELAY := 0.2
	const PEA_SPLAT_SFX := [
		preload("res://assets/audio/SFX/bullet/splat1.ogg"),
		preload("res://assets/audio/SFX/bullet/splat2.ogg"),
		preload("res://assets/audio/SFX/bullet/splat3.ogg"),
	]
	## 电链的伤害归「放电的那株植物」：入口先把来源记在局部变量里。
	## 每跳之间要 await 0.2s，等回来时调用方的 push/pop 早就退出了，
	## 不自己留着，2 跳以后的伤害就只能算「其他」
	var chain_source := Global.get_current_damage_source()
	var visited: Array[Character000Base] = [start_enemy]
	## 命中瞬间被范围电击波及的僵尸算「第 0 跳的参与者」，只压低第 1 跳的优先级
	for zombie in already_electrified:
		if is_instance_valid(zombie) and not visited.has(zombie):
			visited.append(zombie)
	var current: Character000Base = start_enemy
	for i in range(max_chain_times):
		# 等待期间僵尸可能被火爆辣椒等杀掉，先确认上一跳的目标还活着
		if not is_instance_valid(current):
			break
		## preferred：没被本轮电过的；fallback：刚电过的那一撮（兜底才用）
		var preferred: Array[Zombie000Base] = []
		var fallback: Array[Zombie000Base] = []
		for zombie: Zombie000Base in all_zombies_1d:
			if not is_instance_valid(zombie):
				continue
			if zombie.hp_component.is_death:
				continue
			## 传导目标也必须带水
			if not zombie.is_wet():
				continue
			## 不能原地跳自己（否则距离 0、必然命中，链会卡在原地空转）
			if zombie == current:
				continue
			if zombie.global_position.distance_to(current.global_position) > CHAIN_RADIUS:
				continue
			## 刚结算完的这一撮降权而不是排除：先往外跳，外面没人了才在簇内继续传
			if visited.has(zombie):
				fallback.append(zombie)
			else:
				preferred.append(zombie)
		var candidates: Array[Zombie000Base] = preferred
		if candidates.is_empty():
			candidates = fallback
		if candidates.is_empty():
			break
		var next_zombie: Zombie000Base = candidates.pick_random()
		if not is_instance_valid(next_zombie):
			continue
		# 攻击前先记下两个圆心位置和显示行，避免目标中途死亡后再访问已释放节点
		var from_pos := current.global_position
		var to_pos := next_zombie.global_position
		var display_lane := maxi(current.lane, next_zombie.lane)
		## 这一跳是范围伤害：以落点肚脐为圆心，半径内所有湿身僵尸一起吃伤害和麻痹。
		## 然后 visited 整体换成「本轮参与者」——落点 + 这一小撮：
		## 它们只是下一跳的低优先级候选，外面没人了仍然可以被继续电
		visited.clear()
		visited.append(next_zombie)
		for hit_zombie in electric_aoe_hit(to_pos, attack_value, paralyze_time, null, chain_source):
			if not visited.has(hit_zombie):
				visited.append(hit_zombie)
		## 用独立播放器播放，避开防重复池，保证每跳必响
		SoundManager.play_sfx_dedicated(PEA_SPLAT_SFX.pick_random(), sfx_pitch, linear_to_db(sfx_volume))
		_spawn_chain_arc(from_pos, to_pos, display_lane)
		current = next_zombie
		## 每跳之间延迟0.2秒，体现先后顺序
		await get_tree().create_timer(CHAIN_DELAY, false).timeout

## 范围电击：圆心取僵尸肚脐点，只打范围内的湿身僵尸；exclude 用于命中瞬间不重复电目标自己
## damage_source：这一发的伤害归属。电链每跳都隔着 await，那时全局上下文早退了，
##                 所以由链自己把入口捕获的来源一路传进来；空串则取当前上下文
func electric_aoe_hit(center_pos: Vector2, attack_value: int, paralyze_time: float, exclude: Zombie000Base = null, damage_source: StringName = &"") -> Array[Zombie000Base]:
	const AOE_RADIUS := 35.0
	const CENTER_OFFSET := Vector2(0, -42)
	var source := damage_source
	if source == &"":
		source = Global.get_current_damage_source()
	var hit_zombies: Array[Zombie000Base] = []
	var center := center_pos + CENTER_OFFSET
	for zombie: Zombie000Base in all_zombies_1d:
		if not is_instance_valid(zombie):
			continue
		if zombie == exclude:
			continue
		if zombie.hp_component.is_death:
			continue
		if not zombie.is_wet():
			continue
		var zombie_center := zombie.global_position + CENTER_OFFSET
		if zombie_center.distance_to(center) <= AOE_RADIUS:
			var prev_source := Global.push_damage_source(source)
			zombie.be_attacked_bullet(attack_value, Global.AttackMode.Norm, true, false, Global.E_DamageElement.Electric)
			Global.pop_damage_source(prev_source)
			zombie.be_paralyze(paralyze_time)
			hit_zombies.append(zombie)
	return hit_zombies

## 电火点爆：电豌豆打中灼烧僵尸时引爆火苗，周围僵尸吃一次小范围爆炸伤害
## [param play_sound] 脉冲黄桃一次会引爆好几只，共用中心那一声爆炸音，
##                    所以它传 false；电豌豆单发引爆用默认 true
func electric_detonate_burn(zombie: Zombie000Base, play_sound: bool = true) -> void:
	const DETONATE_RANGE := 50.0
	const DETONATE_DAMAGE := 100
	if not is_instance_valid(zombie):
		return
	var center := zombie.global_position + Vector2(0, -42)
	var trigger_lane := zombie.lane
	## 仅对同一行僵尸进行 X 轴距离判定，±50 像素 ≈ 一个格子宽（格子 76~80）
	var hit_zombies: Array[Zombie000Base] = []
	for target in all_zombies_2d[trigger_lane]:
		if target == null or not is_instance_valid(target):
			continue
		if target.hp_component.is_death:
			continue
		if abs(target.global_position.x - center.x) > DETONATE_RANGE:
			continue
		hit_zombies.append(target)
	for target in hit_zombies:
		## 用 Norm 而不是 Penetration：Penetration 分支在扣完二类防具（铁网门就是
		## armor2=1100）后没有把 attack_value 归零，会同一发同时扣门和本体，
		## 打门板僵尸两三下就能隔着门炸死。Norm 会先把伤害停在防具上
		## 飘字用 Orange：火是红的、电是橙黄的，这个爆炸是两者撞出来的，取中间橙
		target.be_attacked_bullet(DETONATE_DAMAGE, Global.AttackMode.Norm, true, false, Global.E_DamageElement.Orange)
	## 火苗被消耗掉
	zombie.cancel_burn()
	## 播放博士机甲爆炸特效
	var explosion_effect: ElectricDetonateExplosion = ELECTRIC_DETONATE_EXPLOSION_SCENE.instantiate()
	explosion_effect.play_sound = play_sound
	explosion_effect.global_position = center
	## 全项目爆炸统一 4000（= Bombs 节点的层级，见 MainGame00Base.tscn）。
	## 原来是 lane*50+40，会被僵尸(+30 之上但低 5 档)以外的元素关系打乱，
	## 也和樱桃等原版炸弹（BombEffectBase 会 reparent 到 Bombs=4000）不一致
	explosion_effect.z_index = 4000
	explosion_effect.z_as_relative = false
	zombies_root.add_child(explosion_effect)
func _spawn_chain_arc(from_pos: Vector2, to_pos: Vector2, display_lane: int) -> void:
	var arc: ElectricChainArc = ELECTRIC_CHAIN_ARC_SCENE.instantiate()
	zombies_root.add_child(arc)
	## 电弧跟着爆炸一起到 4000，否则爆炸提到顶层后会把电弧整个盖住
	arc.setup(from_pos, to_pos, display_lane, 4000)

#endregion

## 最后一波时每秒检查是否有僵尸离开当前视野
func _on_check_zombie_end_wave_timer_timeout() -> void:
	set_zombie_death_over_view()

## 僵尸换行,更新数据
func zombie_update_lane(zombie:Zombie000Base, ori_lane:int):
	if all_zombies_2d[ori_lane].has(zombie):
		all_zombies_2d[ori_lane].erase(zombie)
		all_zombies_2d[zombie.lane].append(zombie)
		zombie.signal_lane_update.disconnect(zombie_update_lane.bind(zombie, ori_lane))
		zombie.signal_lane_update.connect(zombie_update_lane.bind(zombie, zombie.lane))
		#print("僵尸换行")


#region 控制台 所有僵尸死亡
## 所有僵尸死亡
func death_all_zombie():
	for zombie_row:Array in all_zombies_2d:
		if zombie_row.is_empty():
			continue
		for i in range(zombie_row.size()-1, -1, -1):
			var zombie:Zombie000Base = zombie_row[i]
			zombie.character_death_disappear()
#endregion

func can_spawn_skill_zombie(zombie_type: Global.ZombieType, lane: int) -> bool:
	if lane < 0 or lane >= all_zombie_rows.size() or lane >= all_zombies_2d.size():
		return false
	# 目标行及出生点必须仍属于有效场景，避免使用已卸载的行数据。
	var row: ZombieRow = all_zombie_rows[lane]
	if not is_instance_valid(row) or not row.is_inside_tree() or row.is_queued_for_deletion() \
		or not is_instance_valid(row.zombie_create_position):
		return false
	if zombie_type == 0 or not Global.ZombieInfo.has(zombie_type):
		return false
	# 注册场景必须可以实例化，空类型不会进入通用创建入口。
	var scene: PackedScene = Global.get_zombie_info(zombie_type, Global.ZombieInfoAttribute.ZombieScenes) as PackedScene
	if scene == null or not scene.can_instantiate():
		return false
	# Both 表示两栖僵尸，或允许两种类型的行；其余情况要求水陆类型一致。
	var row_type: Global.ZombieRowType = Global.get_zombie_info(zombie_type, Global.ZombieInfoAttribute.ZombieRowType)
	return row_type == Global.ZombieRowType.Both \
		or row.zombie_row_type == Global.ZombieRowType.Both or row_type == row.zombie_row_type

func create_skill_zombie(zombie_type: Global.ZombieType, lane: int, spawn_x: float) -> Zombie000Base:
	if not (main_game.main_game_progress == MainGameManager.E_MainGameProgress.MAIN_GAME) or not is_finite(spawn_x) or not can_spawn_skill_zombie(zombie_type, lane):
		return null
	# 新僵尸挂载到实际目标行，继续沿用该行的绘制层级和后续换行规则。
	var row: ZombieRow = all_zombie_rows[lane]
	# 此处只取标准行高；屋顶坡面高度由僵尸 ready_norm() 根据 X 修正一次。
	var spawn_position := Vector2(spawn_x, row.zombie_create_position.global_position.y)
	if not spawn_position.is_finite():
		return null
	# -1 表示技能生成，不归属自然波次，也不接入自然波次的掉血刷新统计。
	var init_parameters: Dictionary = {
		Zombie000Base.E_ZInitAttr.CharacterInitType: Character000Base.E_CharacterInitType.IsNorm,
		Zombie000Base.E_ZInitAttr.Lane: lane,
		Zombie000Base.E_ZInitAttr.CurrWave: -1,
		
	}
	return create_norm_zombie(zombie_type, row, init_parameters, spawn_position)

func create_skill_bungi(target_cell: PlantCell, anchor: Marker2D, on_created: Callable = Callable()) -> Zombie021Bungi:
	if not (main_game.main_game_progress == MainGameManager.E_MainGameProgress.MAIN_GAME) or not is_instance_valid(target_cell) \
		or target_cell.is_queued_for_deletion() or not target_cell.is_inside_tree() \
		or not main_game.is_ancestor_of(target_cell) or target_cell.get_bungi_target() == null:
		return null
	# 目标所在行，不使用展示用的一起始行号。
	var lane: int = target_cell.row_col.x
	if not can_spawn_skill_zombie(Global.ZombieType.Z021Bungi, lane):
		return null
	# 父节点沿用实际僵尸行，保持现有行层级和死亡登记方式。
	var row: ZombieRow = all_zombie_rows[lane]
	# 根节点使用落点基准；身体上方偏移由蹦极自身处理，坡面由 ready_norm 修正一次。
	var spawn_position := Vector2(target_cell.global_position.x + target_cell.size.x / 2.0,
		row.zombie_create_position.global_position.y)
	if not spawn_position.is_finite():
		return null
	# 技能生成不归属自然波次，但仍正常计入场上僵尸数量。
	var init_parameters: Dictionary = {
		Zombie000Base.E_ZInitAttr.CharacterInitType: Character000Base.E_CharacterInitType.IsNorm,
		Zombie000Base.E_ZInitAttr.Lane: lane,
		Zombie000Base.E_ZInitAttr.CurrWave: -1,
		
	}
	return create_norm_zombie(Global.ZombieType.Z021Bungi, row, init_parameters,
		spawn_position, _initialize_skill_bungi.bind(target_cell, anchor, on_created)) as Zombie021Bungi

func _initialize_skill_bungi(zombie: Zombie021Bungi, target_cell: PlantCell, anchor: Marker2D, on_created: Callable) -> void:
	# 博士已经通过进入动画表现召唤，蹦极入树后隐藏靶子并立即下降。
	zombie.plant_cell = target_cell
	zombie.boss_rope_anchor = anchor
	if on_created.is_valid():
		on_created.call(zombie)
