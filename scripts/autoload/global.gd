extends Node

func _ready() -> void:
	## 读取当前用户名
	var is_have_user = _load_current_user()
	if OS.has_feature("android"):
		Engine.max_fps = 60
		add_child(preload("res://scripts/autoload/android_navigation.gd").new())
		# 手机首次打开就能进入菜单，仍可在用户名牌中改名、切换用户。
		if not is_have_user and add_user("玩家") == "":
			curr_user_name = "玩家"
			_save_user_names()
			save_global_game_data()
	if is_have_user:
		## 加载全局数据存档
		load_global_game_data()
	## 创建全局数据自动存档计时器
	_create_save_game_timer()
	## 更新游戏场景可以刷新的白名单
	update_whitelist_refresh_zombie_types_with_zombie_row_type()
	## 更新罐子可以刷新的白名单
	update_whitelist_plant_types_with_pot()

var main_game:MainGameManager
var game_para:ResourceLevelData

#region 图鉴信息
var data_almanac:Dictionary
const PathDataAlmanac := "res://data/almanac_data.json"
#endregion

#region 用户数据 存档
#region 用户名
## 当前用户名
var curr_user_name:String = String()
## 所有用户名
var all_user_name:Array[String] = []
## 用户更新信号
signal signal_users_update

## 当前用户配置文件路径（单独存储用户名）
const CURRENT_USER_CONFIG_PATH := "user://current_user.ini"

## 从单独文件加载当前用户名和用户列表
func _load_current_user() -> bool:
	var config := ConfigFile.new()
	var err = config.load(CURRENT_USER_CONFIG_PATH)
	if err == OK:
		curr_user_name = config.get_value("user", "current_user", "")
		all_user_name = config.get_value("user", "all_user", [])
		print("✅ 成功加载当前用户: ", curr_user_name)
		print("✅ 已加载用户列表: ", all_user_name)
		return true
	else:
		print("⚠️ 用户配置文件不存在")
		curr_user_name = ""
		all_user_name.clear()
		return false

## 保存当前用户名到单独文件
func _save_user_names():
	var config := ConfigFile.new()
	config.set_value("user", "current_user", curr_user_name)
	config.set_value("user", "all_user", all_user_name)
	var err = config.save(CURRENT_USER_CONFIG_PATH)
	if err == OK:
		print("✅ 当前用户已保存: ", curr_user_name)
	else:
		push_error("❌ 保存当前用户失败: ", err)


## 增加新用户接口
func add_user(new_user_name:String) -> String:
	new_user_name = new_user_name.strip_edges()
	if new_user_name == "":
		print("❌ 用户名不能为空")
		return "用户名不能为空"
	if all_user_name.has(new_user_name):
		print("❌ 用户已存在: ", new_user_name)
		return "用户已存在"

	all_user_name.append(new_user_name)
	_save_user_names()
	## 创建用户存档文件夹
	_ensure_save_directory_exists(new_user_name)
	print("✅ 成功添加用户: ", new_user_name)
	signal_users_update.emit()
	return ""

## 删除用户接口
func delete_user(user_name:String) -> String:
	if not all_user_name.has(user_name):
		print("❌ 用户不存在: ", user_name)
		return "用户不存在"
	if user_name == curr_user_name:
		print("❌ 不能删除当前登录用户")
		return "不能删除当前登录用户"

	# 删除用户存档目录
	var user_dir_path = "user://" + user_name
	if DirAccess.dir_exists_absolute(user_dir_path):
		delete_folder(user_dir_path)
		print("✅ 已删除用户存档目录: ", user_dir_path)

	# 从用户列表移除
	all_user_name.erase(user_name)
	_save_user_names()
	signal_users_update.emit()
	print("✅ 成功删除用户: ", user_name)
	return ""

## 切换用户接口
func switch_user(target_user_name:String) -> String:
	target_user_name = target_user_name.strip_edges()
	if not all_user_name.has(target_user_name):
		print("❌ 用户不存在: ", target_user_name)
		return "用户不存在"

	print("保存当前用户游戏数据并切换用户")
	## 保存当前用户数据
	save_global_game_data()

	## 切换用户并加载数据
	curr_user_name = target_user_name
	_save_user_names()
	load_global_game_data()

	signal_users_update.emit()
	print("✅ 成功切换到用户: ", curr_user_name)
	return ""

## 重命名用户接口
func rename_user(old_name:String, new_name:String) -> String:
	old_name = old_name.strip_edges()
	new_name = new_name.strip_edges()
	if new_name == "":
		print("❌ 新用户名不能为空")
		return "新用户名不能为空"
	if old_name == new_name:
		print("❌ 新用户名不能与原用户名相同")
		return "新用户名不能与原用户名相同"
	if not all_user_name.has(old_name):
		print("❌ 原用户不存在: ", old_name)
		return "原用户不存在"
	if all_user_name.has(new_name):
		print("❌ 新用户名已存在: ", new_name)
		return "新用户名已存在"

	# 迁移存档目录
	var old_dir_path = "user://" + old_name
	var new_dir_path = "user://" + new_name

	if DirAccess.dir_exists_absolute(old_dir_path):
		var err = DirAccess.rename_absolute(old_dir_path, new_dir_path)
		if err != OK:
			print("❌ 迁移存档目录失败，错误码: ", err)
			return "迁移存档目录失败，错误码"
		print("✅ 存档目录已从 ", old_dir_path, " 迁移到 ", new_dir_path)

	# 更新用户列表
	var old_index = all_user_name.find(old_name)
	all_user_name[old_index] = new_name

	# 如果重命名的是当前用户，更新当前用户名
	if old_name == curr_user_name:
		curr_user_name = new_name

	# 保存配置
	_save_user_names()

	print("✅ 用户已从重命名: ", old_name, " -> ", new_name)
	signal_users_update.emit()

	return ""


#endregion

func delete_folder(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("无法打开目录: " + path)
		return

	# 删除所有文件
	for file in dir.get_files():
		var file_path = path.path_join(file)
		var err = dir.remove(file_path)
		if err != OK:
			push_error("删除文件失败: " + file_path)

	# 删除所有子目录（递归）
	for sub in dir.get_directories():
		delete_folder(path.path_join(sub))

	# 删除自身目录
	var parent_dir := DirAccess.open(path.get_base_dir())
	if parent_dir:
		parent_dir.remove(path)

#region 全局游戏数据
#region 金币
## 金币数量
var coin_value : int = DefaultCoinValue:
	set(value):
		coin_value_change.emit()
		## 若存在金币显示ui 更新金币
		coin_value = value
		if coin_value_label:
			coin_value_label.update_label()
## 默认金币数量
const DefaultCoinValue:int = 0

## 金币改变信号
signal coin_value_change
## 显示金币的label
var coin_value_label:CoinBankLabel

## 生产金币,按概率生产，概率和为1, 将金币生产在coin_bank_bank（coin_value_label）节点下
## 概率顺序为 银币金币和钻石
func create_coin(probability:Array=[0.5, 0.5, 0], global_position_new_coin:Vector2=Vector2.ZERO, target_position:Vector2=Vector2(randf_range(-50, 50), randf_range(80, 90))):
	coin_value_label.update_label()
	## 如果当前场景有金币值的label,将金币生产在coin_bank_bank（coin_value_label）节点下
	if is_instance_valid(coin_value_label):
		assert(probability[0] + probability[1] + probability[2], "概率和不为1")
		var r = randf()
		var new_coin:Coin
		if r < probability[0]:
			new_coin = SceneRegistry.COIN_SILVER.instantiate()
		elif r < probability[0] + probability[1]:
			new_coin = SceneRegistry.COIN_GOLD.instantiate()
		else:
			new_coin = SceneRegistry.COIN_DIAMOND.instantiate()
		coin_value_label.add_child(new_coin)
		## 主游戏场景中,摄像位置修正
		if is_instance_valid(main_game):
			global_position_new_coin -= main_game.camera_2d.global_position
		new_coin.global_position = global_position_new_coin
		## 抛物线发射金币
		new_coin.launch(target_position)
	else:
		printerr("生成金币但没有coin_value_label")
#endregion

#region 花园
# TODO:暂时先写global，后面要改?
# 也可能不改 -- 20250907
## 掉落花园植物
func create_garden_plant(global_position_new_garden_plant:Vector2):
	coin_value_label.update_label()

	var new_garden_plant:Present = SceneRegistry.PRESENT.instantiate()

	coin_value_label.add_child(new_garden_plant)
	## 主游戏场景中,摄像位置修正
	if is_instance_valid(main_game):
		global_position_new_garden_plant -= main_game.camera_2d.global_position
	new_garden_plant.global_position = global_position_new_garden_plant
	SoundManager.play_other_SFX("chime")

## 当前花园的新增植物数量，进入花园时处理
var curr_num_new_garden_plant :int = DefaultCurrNumNewGardenPlant
## 默认花园新增植物数量
const DefaultCurrNumNewGardenPlant:int =3

## 花园数据
var garden_data:Dictionary = DefaultGardenData.duplicate(true)
## 默认花园数据
const DefaultGardenData:Dictionary = {
	"num_bg_page_0":1,
	"num_bg_page_1":1,
	"num_bg_page_2":1,
}
#endregion

#region 关卡状态
## 场上是否已有一只僵王博士（关卡运行时状态，不存档）。
## 由 HM_Character 在召唤成功时置 true、僵王离开场景树时置 false；
## Card.judge_card_ready() 读它来决定僵王卡是否锁定。
var zombie_boss_alive := false

## 当前所有的关卡游戏状态[save_game_name, Dictionary]
var curr_all_level_state_data:Dictionary = DefaultCurrAllLevelStateData.duplicate(true)
const DefaultCurrAllLevelStateData:Dictionary = {}
"""
## 一个关卡的游戏状态的例子
var curr_one_level_state_data:Dictionary = {
	"IsSuccess":false,
	"IsHaveMultiRoundSaveGameData":false,
	"CurrGameRound":1
}
"""
#endregion
#endregion

#region 自动保存全局数据存档
func _create_save_game_timer():
	var save_game_timer = Timer.new()

	save_game_timer.wait_time = 60
	save_game_timer.one_shot = false
	save_game_timer.autostart = true
	add_child(save_game_timer)
	# 连接超时信号
	save_game_timer.timeout.connect(_on_save_game_timer_timeout)


func _on_save_game_timer_timeout():
	print("自动保存全局数据存档")
	save_global_game_data()
#endregion

#region 保存数据

#region 存档全局数据
## 主游戏存档文件夹名字
const MainGameSaveDirName := "main_game_saves_data"
## 当前全局数据存档系统版本号
const SaveGameVersion:="20251130"

## 验证并创建存档文件夹，创建用户名时调用
func _ensure_save_directory_exists(user_name:String):
	var save_dir_path = "user://" + user_name + "/" + MainGameSaveDirName
	if not DirAccess.dir_exists_absolute(save_dir_path):
		var err = DirAccess.make_dir_recursive_absolute(save_dir_path)
		if err == OK:
			print("✅ 创建存档文件夹成功：", save_dir_path)
		else:
			push_error("❌ 创建存档文件夹失败，错误码：", err)
	else:
		print("存在存档文件")

## 保存全局数据存档到 JSON 文件
func save_global_game_data() -> void:
	if curr_user_name.is_empty():
		print("当前用户名不存在，无法保存全局数据存档")
		return
	print("保存全局数据存档")
	var data = {
		"version": SaveGameVersion,
		"coin_value": coin_value,
		"garden_data": garden_data,
		"curr_num_new_garden_plant": curr_num_new_garden_plant,
		"curr_all_level_state_data": curr_all_level_state_data,
	}
	var save_game_path = "user://" + curr_user_name + "/GlobalSaveGame.json"
	save_json(data, save_game_path)

## 加载全局数据档
func load_global_game_data() -> void:
	print("加载全局数据存档")
	var save_game_path = "user://" + curr_user_name + "/GlobalSaveGame.json"
	var data = load_json(save_game_path) as Dictionary
	coin_value = data.get("coin_value", DefaultCoinValue)
	curr_num_new_garden_plant = data.get("curr_num_new_garden_plant", DefaultCurrNumNewGardenPlant)
	garden_data = data.get("garden_data", DefaultGardenData.duplicate(true))
	curr_all_level_state_data = data.get("curr_all_level_state_data", DefaultCurrAllLevelStateData.duplicate(true))
#endregion

#region 保存上次选卡信息
## 植物选卡和僵尸选卡
var selected_cards := []
func save_selected_cards():
	print("保存选卡信息存档")
	var data:Dictionary = {
		"selected_cards" : selected_cards,
	}
	var selected_cards_path =  "user://" + curr_user_name + "/selected_cards.json"
	save_json(data, selected_cards_path)

func load_selected_cards():
	print("加载选卡信息存档")
	var selected_cards_path =  "user://" + curr_user_name + "/selected_cards.json"
	var data = load_json(selected_cards_path) as Dictionary
		# 加载数据
	selected_cards = data.get("selected_cards", [])
#endregion

#region 保存数据方法
## 保存数据到json
func save_json(data:Dictionary, path:String):
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("❌ 无法打开文件进行写入: %s" % path)
		return false

	var json_text := JSON.stringify(data, "\t")  # 可读性更强
	file.store_string(json_text)
	file.close()
	print("✅ 存档已保存到", path)

## 从json中读取数据
func load_json(path:String):
	if not FileAccess.file_exists(path):
		print("⚠️ 存档文件不存在: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		print("❌ 无法打开文件进行读取: %s" % path)
		return {}
	var json_text := file.get_as_text()
	file.close()
	var result = JSON.parse_string(json_text)
	if result == null:
		push_error("❌ JSON 解析失败")
		return {}

	print("✅ 成功读取json文件:", path)
	return result
#endregion

#endregion

#region 用户配置相关

## 用户选项控制台
var auto_collect_sun := false
var auto_collect_coin := false
var disappear_spare_card_Placeholder := false:
	set(value):
		disappear_spare_card_Placeholder = value
		signal_change_disappear_spare_card_placeholder.emit()
## 卡槽显示改变,隐藏多余卡槽
signal signal_change_disappear_spare_card_placeholder

## 需要区分植物和僵尸，因此将值作为参数发射
var display_plant_HP_label := false:
	set(value):
		display_plant_HP_label = value
		signal_change_display_plant_HP_label.emit(display_plant_HP_label)
## 血量显示改变信号
signal signal_change_display_plant_HP_label(value:bool)

var display_zombie_HP_label := false:
	set(value):
		display_zombie_HP_label = value
		signal_change_display_zombie_HP_label.emit(display_zombie_HP_label)

## 血量显示改变信号
signal signal_change_display_zombie_HP_label(value:bool)

## ── 伤害数字飘字（伤害量化显化）───────────────
## 伤害元素：**只用来决定飘字颜色**，不参与任何伤害/元素反应的结算。
## 由伤害来源在调用受击接口时显式传入，默认 Normal（米白字）。
enum E_DamageElement {
	Normal = 0,
	Fire,		## 火系：红
	Ice,		## 冰系：蓝
	Water,		## 水系：青绿
	Electric,	## 电系：橙黄
	Orange,		## 火+电（火电爆炸）：橙，取红与橙黄之间，一眼看出是两种元素撞出来的
	HeldArmor,  ## 手持防具耐久损失，灰色飘字
}
## 受击时在僵尸身上弹出一个数字（真实扣血值，含护甲分摊）
var is_show_damage_number := true
## 飘字相对受击点再往上抬多少（僵尸原点在脚底，抬到身体中部）
const DAMAGE_NUMBER_Y_OFFSET := -70.0
## 同一受击点短时间连出好几个数字时（电豌豆+电火引爆、连击溅射等），
## 后来的那个整体往下错开这么多像素，让两个数字上下分开而不是叠成一坨。
## 28px 字号 + 8px 描边，单行字高约 36px，取 40 留一点缝。
const DAMAGE_NUMBER_STACK_GAP := 40.0
## 只有在这个时间窗内生成的飘字才参与错开计算（窗口外前一个已经飘远/淡出了）
const DAMAGE_NUMBER_STACK_WINDOW := 0.30
## 屏幕坐标距离在这个范围内算「同一个受击点」
const DAMAGE_NUMBER_STACK_RADIUS := 34.0
## 最多往下错几层，防止极端情况下一串数字排到屏幕外
const DAMAGE_NUMBER_STACK_MAX_LEVEL := 2
var _damage_number_scene: PackedScene
## 最近生成的飘字记录：[{ pos: Vector2(受击点在特效层中的坐标), time: int(毫秒) }]
var _recent_damage_number_spots: Array[Dictionary] = []

## 生成一个伤害数字
## 本体从脚底上移，手持防具直接使用受击框中心。
## [param world_pos] 受击者世界坐标
## [param value] 这一发打进来的伤害
## [param element] 伤害元素，决定飘字配色
func spawn_damage_number(world_pos: Vector2, value: int, element: int = E_DamageElement.Normal) -> void:
	if not is_show_damage_number or value <= 0:
		return
	var effect_layer := _damage_number_layer()
	if effect_layer == null:
		return
	var anchor := world_pos
	if element != E_DamageElement.HeldArmor:
		anchor.y += DAMAGE_NUMBER_Y_OFFSET
	# 探路的特效层跟随镜头，直接用世界坐标，避免重复缩放和平移。
	var base_pos := anchor
	if not (effect_layer is CanvasLayer and effect_layer.follow_viewport_enabled):
		base_pos = effect_layer.get_viewport().get_canvas_transform() * anchor
	## 同一个受击点短时间内连出多个数字（例如电豌豆 30 + 电火引爆 100），往下错开避免重叠
	var offset := float(_damage_number_stack_level(base_pos)) * DAMAGE_NUMBER_STACK_GAP
	_make_damage_number(effect_layer, value, base_pos + Vector2.DOWN * offset, element)
	## 记录的是「未错开」的受击点，后续飘字靠它判断是不是同一个点
	_recent_damage_number_spots.append({"pos": base_pos, "time": Time.get_ticks_msec()})


## 飘字挂载层；拿不到返回 null
func _damage_number_layer() -> Node:
	# 独立小游戏也可以在场景根节点下提供同名特效层。
	var scene: Node = main_game if is_instance_valid(main_game) else get_tree().current_scene
	if not is_instance_valid(scene):
		return null
	var effect_layer := scene.get_node_or_null(^"CanvasLayerEffect")
	if effect_layer == null:
		return null
	if _damage_number_scene == null:
		_damage_number_scene = load("res://scenes/fx/damage_number.tscn") as PackedScene
	if _damage_number_scene == null:
		return null
	return effect_layer


## 实例化并摆好一个飘字节点
func _make_damage_number(effect_layer: Node, value: int, layer_pos: Vector2, element: int) -> void:
	var number_node := _damage_number_scene.instantiate() as DamageNumber
	if number_node == null:
		return
	effect_layer.add_child(number_node)
	number_node.setup(value, layer_pos, element)


## 本次飘字应该往下错开几层：统计时间窗内落在同一受击点的历史飘字数量
func _damage_number_stack_level(base_pos: Vector2) -> int:
	var now_ms := Time.get_ticks_msec()
	var window_ms := int(DAMAGE_NUMBER_STACK_WINDOW * 1000.0)
	var level := 0
	## 倒序清理过期的，顺便数一下同点的
	for i in range(_recent_damage_number_spots.size() - 1, -1, -1):
		var entry: Dictionary = _recent_damage_number_spots[i]
		if now_ms - int(entry["time"]) > window_ms:
			_recent_damage_number_spots.remove_at(i)
			continue
		var spot: Vector2 = entry["pos"]
		if spot.distance_to(base_pos) <= DAMAGE_NUMBER_STACK_RADIUS:
			level += 1
	return mini(level, DAMAGE_NUMBER_STACK_MAX_LEVEL)

## ── 伤害统计（关卡结束 / 退出关卡时弹出的结算面板）───────────────
## 记账点在 `HpComponentZombie.Hp_loss()`，记的是**这一发打进来的伤害**（和飘字同源），
## 不区分扣在防具还是本体，所以面板总和 = 玩家看到的数字之和。
## key 是伤害来源：
##   `plant_<plant_type>`  由植物造成（子弹/炸弹/近战）
##   `hammer`              锤子
##   `other`               没有标注来源的（元素反应、系统伤害等）
const DAMAGE_SOURCE_HAMMER := &"hammer"
const DAMAGE_SOURCE_OTHER := &"other"
## 本次关卡各来源累计伤害 { StringName: int }
var damage_stats: Dictionary = {}
## 增伤是总伤害中的一部分，独立展示，不再加到总伤害。
var bonus_damage_stats: Dictionary = {}

const DamageBoost := preload("res://scripts/bullet/damage_boost.gd")

## 与伤害来源同步入栈，嵌套的其他攻击不继承本发的增伤。
var _boost_stack: Array[DamageBoost] = []
## 正在结算的伤害来源：由发起方 push，结算完 pop（子弹/炸弹/锤子等）
var _damage_source: StringName = &""
var _damage_stats_panel: CanvasLayer
## 本次关卡已经在"结算 + 离开"流程里了（防止两条退出路径打架）
var _is_leaving_level := false

## 把植物类型转成伤害来源 key
func make_plant_damage_source(plant_type: int) -> StringName:
	return StringName("plant_%d" % plant_type)

## 标记接下来这段结算的伤害来源，返回上一个来源（结算完要还原）
func push_damage_source(source: StringName, boost: DamageBoost = null) -> StringName:
	_boost_stack.append(boost)
	var prev := _damage_source
	_damage_source = source
	return prev

## 还原伤害来源
func pop_damage_source(prev: StringName) -> void:
	_boost_stack.pop_back()
	_damage_source = prev

## 读当前正在结算的来源。给"延迟/异步结算"用：函数入口把来源记在局部变量里，
## 等 await 之后（上下文早退出了）再挂回去，例如电链的后续跳、电火引爆
func get_current_damage_source() -> StringName:
	return _damage_source

## 记一笔僵尸受到的伤害（由 HpComponentZombie.Hp_loss 调用）
func record_zombie_damage(amount: int) -> void:
	if amount <= 0:
		return
	var source := _damage_source
	if source == &"":
		source = DAMAGE_SOURCE_OTHER
	damage_stats[source] = int(damage_stats.get(source, 0)) + amount

	if _boost_stack.is_empty() or _boost_stack.back() == null:
		return
	var boost: DamageBoost = _boost_stack.back()
	# 双倍强化记飘字的一半。保留小数，整局汇总后再取整。
	var bonus := amount * (1.0 - boost.base_fraction)
	if bonus > 0.0:
		bonus_damage_stats[boost.source] = float(bonus_damage_stats.get(boost.source, 0.0)) + bonus

## 清空统计（每次进关卡时调用）
func reset_damage_stats() -> void:
	damage_stats.clear()
	bonus_damage_stats.clear()
	_boost_stack.clear()
	_damage_source = &""
	_is_leaving_level = false

## 来源显示名
func get_damage_source_name(source: StringName) -> String:
	match source:
		DAMAGE_SOURCE_HAMMER:
			return "锤子"
		DAMAGE_SOURCE_OTHER:
			return "其他"
	var text := String(source)
	if not text.begins_with("plant_"):
		return text
	var plant_type := int(text.trim_prefix("plant_"))
	return get_plant_display_name(plant_type)

## 植物中文名（取自图鉴数据），查不到退回英文名
func get_plant_display_name(plant_type: int) -> String:
	if not PlantInfo.has(plant_type):
		return "未知植物"
	var plant_name := str(get_plant_info(plant_type, PlantInfoAttribute.PlantName))
	## 图鉴数据平时是进图鉴场景才懒加载的，这里要自己补一下（玩家没开过图鉴也能显示中文名）
	if data_almanac.is_empty():
		data_almanac = load_json(PathDataAlmanac)
	if data_almanac.has("Plant") and data_almanac["Plant"].has(plant_name):
		return str(data_almanac["Plant"][plant_name].get("名字", plant_name))
	return plant_name

## 来源对应的植物类型，非植物返回 Global.PlantType.Null（面板不给它画卡片）
func get_damage_source_plant_type(source: StringName) -> int:
	var text := String(source)
	if not text.begins_with("plant_"):
		return PlantType.Null
	return int(text.trim_prefix("plant_"))

## 按伤害从高到低排好序的统计：[{source, name, value, plant_type}]
func get_damage_stats_sorted(bonus_only := false) -> Array[Dictionary]:
	var totals := bonus_damage_stats if bonus_only else damage_stats
	var list: Array[Dictionary] = []
	for source: StringName in totals.keys():
		var value := roundi(float(totals[source])) if bonus_only else int(totals[source])
		if value <= 0:
			continue
		list.append({
			"source": source,
			"name": get_damage_source_name(source),
			"value": value,
			"plant_type": get_damage_source_plant_type(source),
		})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["value"]) > int(b["value"]))
	return list

## 伤害数字转人读文本：1 万以下原样，1 万以上按「万 / 亿」缩写
func format_damage_value(value: int) -> String:
	if value < 10000:
		return str(value)
	if value < 100000000:
		return "%.2f万" % (float(value) / 10000.0)
	return "%.2f亿" % (float(value) / 100000000.0)

## 伤害统计面板的按钮选项：调用方传哪几个，玩家点了就把 key 返回给调用方
## 只有「输掉」那种需要玩家做选择时才给两个按钮；赢了 / 玩家自己点的退出（重开、回主菜单）
## 动作早就定了，面板只是看一眼数据，给一个「关闭」就够
const DAMAGE_STATS_OPTION_RESTART := &"restart"
const DAMAGE_STATS_OPTION_MAIN_MENU := &"main_menu"
const DAMAGE_STATS_OPTION_CLOSE := &"close"
## 内部用：已经有一条退出路径在跑，后来者什么都不该做
const DAMAGE_STATS_OPTION_BUSY := &"busy"
## 内部用：本关一点伤害都没有，面板没内容可展示，直接跳过
const DAMAGE_STATS_OPTION_NO_DATA := &"no_data"
const DAMAGE_STATS_OPTION_TEXTS := {
	DAMAGE_STATS_OPTION_RESTART: "重新开始",
	DAMAGE_STATS_OPTION_MAIN_MENU: "返回主菜单",
	DAMAGE_STATS_OPTION_CLOSE: "关闭",
}

## 本关有没有造成过伤害（面板是空的话就没必要弹）
func has_damage_stats() -> bool:
	for value: int in damage_stats.values():
		if value > 0:
			return true
	return false

## 面板美术风格（对齐原版图鉴/结算的那两套框）
##   STONE：灰色石框（原版"输掉"结算）
##   WOOD ：棕色木框（原版图鉴那种，赢、玩家主动退出时用）
enum E_DamagePanelStyle {
	STONE,
	WOOD,
}

## 弹出伤害统计面板，返回玩家点的按钮 key（options 里的一项）
## 返回 DAMAGE_STATS_OPTION_BUSY = 已经有面板在显示 / 已经有退出流程在跑，
## 调用方必须直接 return，不要再切场景（失败时"自动弹结算"和"点菜单退出"可能同时触发）
## 返回 DAMAGE_STATS_OPTION_NO_DATA = 本关零伤害，没弹面板，调用方按自己原流程继续
## 注意：每条退出路径都要 await 一下，保证它始终是协程（调用方统一用 await）
func show_damage_stats_panel(options: Array = [DAMAGE_STATS_OPTION_CLOSE],
		style: E_DamagePanelStyle = E_DamagePanelStyle.STONE) -> StringName:
	if not is_instance_valid(main_game):
		await get_tree().process_frame
		return DAMAGE_STATS_OPTION_BUSY
	if is_instance_valid(_damage_stats_panel) or _is_leaving_level:
		await get_tree().process_frame
		return DAMAGE_STATS_OPTION_BUSY
	## 一点伤害都没有：别弹一个空面板糊玩家一脸
	if not has_damage_stats():
		await get_tree().process_frame
		return DAMAGE_STATS_OPTION_NO_DATA
	var panel_script: Script = load("res://scripts/ui/damage_stats_panel.gd")
	## 用无类型变量：面板是 CanvasLayer 的子类脚本，静态类型上拿不到 chosen 信号
	var panel = null
	if panel_script != null:
		panel = panel_script.new()
	if panel == null:
		await get_tree().process_frame
		return DAMAGE_STATS_OPTION_CLOSE
	## 必须在 add_child 之前设置：_ready() 里就要按选项建按钮
	panel.setup_options(options)
	panel.setup_style(style)
	main_game.add_child(panel)
	_damage_stats_panel = panel
	var choice: StringName = await panel.chosen
	_damage_stats_panel = null
	_is_leaving_level = true
	return choice

var card_slot_top_mouse_focus := false:
	set(value):
		card_slot_top_mouse_focus = value
		signal_change_card_slot_top_mouse_focus.emit()
signal signal_change_card_slot_top_mouse_focus

## 鼠标是否在卡槽UI上（用于手持道具/卡片放回原卡槽的判断）
var is_mouse_on_card_slot := false

## 静态迷雾
var fog_is_static := false:
	set(value):
		fog_is_static = value
		signal_fog_is_static.emit()

signal signal_fog_is_static

var plant_be_shovel_front := true	## 预铲除植物本格置顶

## 打开所有关卡，默认为冒险开放1关，其余开放三关,无尽模式默认开放
var open_all_level := false

var time_scale := 1.0

func save_config():
	var config_path := "user://" + curr_user_name + "/config.ini"
	print("保存游戏控制台数据：", config_path)
	var config := ConfigFile.new()
	## 音乐相关
	config.set_value("audio", "master", SoundManager.get_volum(SoundManager.Bus.MASTER))
	config.set_value("audio", "bgm", SoundManager.get_volum(SoundManager.Bus.BGM))
	config.set_value("audio", "sfx", SoundManager.get_volum(SoundManager.Bus.SFX))
	# 用户选项控制台相关
	config.set_value("user_control", "auto_collect_sun", auto_collect_sun)
	config.set_value("user_control", "auto_collect_coin", auto_collect_coin)
	config.set_value("user_control", "disappear_spare_card_Placeholder", disappear_spare_card_Placeholder)
	config.set_value("user_control", "display_plant_HP_label", display_plant_HP_label)
	config.set_value("user_control", "display_zombie_HP_label", display_zombie_HP_label)
	config.set_value("user_control", "card_slot_top_mouse_focus", card_slot_top_mouse_focus)
	config.set_value("user_control", "fog_is_static", fog_is_static)
	config.set_value("user_control", "plant_be_shovel_front", plant_be_shovel_front)
	config.set_value("user_control", "open_all_level", open_all_level)

	config.save(config_path)



func load_config():
	var config := ConfigFile.new()
	var config_path := "user://" + curr_user_name + "/config.ini"
	print("加载游戏控制台数据：", config_path)
	config.load(config_path)

	SoundManager.set_volume(
		SoundManager.Bus.MASTER,
		config.get_value("audio", "master", 1)
	)

	SoundManager.set_volume(
		SoundManager.Bus.BGM,
		config.get_value("audio", "bgm", 0.5)
	)

	SoundManager.set_volume(
		SoundManager.Bus.SFX,
		config.get_value("audio", "sfx", 0.5)
	)

	auto_collect_sun = config.get_value("user_control", "auto_collect_sun", false)
	auto_collect_coin = config.get_value("user_control", "auto_collect_coin", false)
	disappear_spare_card_Placeholder = config.get_value("user_control", "disappear_spare_card_Placeholder", false)
	display_plant_HP_label = config.get_value("user_control", "display_plant_HP_label", false)
	display_zombie_HP_label = config.get_value("user_control", "display_zombie_HP_label", false)
	card_slot_top_mouse_focus = config.get_value("user_control", "card_slot_top_mouse_focus", false)
	fog_is_static = config.get_value("user_control", "fog_is_static", false)
	plant_be_shovel_front = config.get_value("user_control", "plant_be_shovel_front", true)
	open_all_level = config.get_value("user_control", "open_all_level", false)
	open_all_level = true  # 调试用：解锁全部关卡
#endregion

#region 当前植物和僵尸
var curr_plant = [
	PlantType.P001PeaShooterSingle,
	PlantType.P002SunFlower,
	PlantType.P003CherryBomb,
	PlantType.P004WallNut,
	PlantType.P005PotatoMine,
	PlantType.P006SnowPea,
	PlantType.P007Chomper,
	PlantType.P008PeaShooterDouble,

	PlantType.P009PuffShroom,
	PlantType.P010SunShroom,
	PlantType.P011FumeShroom,
	PlantType.P012GraveBuster,
	PlantType.P013HypnoShroom,
	PlantType.P014ScaredyShroom,
	PlantType.P015IceShroom,
	PlantType.P016DoomShroom,

	PlantType.P017LilyPad,
	PlantType.P018Squash,
	PlantType.P019ThreePeater,
	PlantType.P020TangleKelp,
	PlantType.P021Jalapeno,
	PlantType.P022Caltrop,
	PlantType.P023TorchWood,
	PlantType.P024TallNut,

	PlantType.P025SeaShroom,
	PlantType.P026Plantern,
	PlantType.P027Cactus,
	PlantType.P028Blover,
	PlantType.P029SplitPea,
	PlantType.P030StarFruit,
	PlantType.P031Pumpkin,
	PlantType.P032MagnetShroom,

	PlantType.P033CabbagePult,
	PlantType.P034FlowerPot,
	PlantType.P035CornPult,
	PlantType.P036CoffeeBean,
	PlantType.P037Garlic,
	PlantType.P038UmbrellaLeaf,
	PlantType.P039MariGold,
	PlantType.P040MelonPult,

	PlantType.P041GatlingPea,
	PlantType.P042TwinSunFlower,
	PlantType.P043GloomShroom,
	PlantType.P044Cattail,
	PlantType.P045WinterMelon,
	PlantType.P046GoldMagnet,
	PlantType.P047SpikeRock,
	PlantType.P048CobCannon,
	PlantType.P059FirePea,
	PlantType.P060ElectricPea,
	PlantType.P061FireMelonPult,
	PlantType.P062WaterPea,
	PlantType.P063WaterBasin,

	PlantType.P065QiongJiangYuLu,
	PlantType.P066EMPeach,
	PlantType.P067LotusFairy,
	PlantType.P068ShotgunShooter,
	PlantType.P069CoconutCannon,

	#PlantType.P049PeaShooterDoubleReverse,
	#PlantType.P1001WallNutBowling,
	#PlantType.P1002WallNutBowlingBomb,
	#PlantType.P1003WallNutBowlingBig,
]

var curr_zombie = [
	ZombieType.Z001Norm,
	ZombieType.Z002Flag,
	ZombieType.Z003Cone,
	ZombieType.Z004PoleVaulter,
	ZombieType.Z005Bucket,

	ZombieType.Z006Paper,
	ZombieType.Z007ScreenDoor,
	ZombieType.Z008Football,
	ZombieType.Z009Jackson,
	ZombieType.Z010Dancer,

	ZombieType.Z011Duckytube,
	ZombieType.Z012Snorkle,
	ZombieType.Z013Zamboni,
	ZombieType.Z014Bobsled,
	ZombieType.Z015Dolphinrider,

	ZombieType.Z016Jackbox,
	ZombieType.Z017Balloon,
	ZombieType.Z018Digger,
	ZombieType.Z019Pogo,
	ZombieType.Z020Yeti,

	ZombieType.Z021Bungi,
	ZombieType.Z022Ladder,
	ZombieType.Z023Catapult,
	ZombieType.Z024Gargantuar,
	ZombieType.Z025Imp,
	### 单人雪橇车小队僵尸
	ZombieType.Z1001BobsledSingle,

	### 僵王博士：单独占最后一行。前面两个 Null 是网格占位（僵尸页 5 列），
	### 垫 2 格让它落在第 6 行第 3 列，正好居中。
	ZombieType.Null,
	ZombieType.Null,
	ZombieType.Z026Boss,
]
#endregion

#region 游戏相关

#region 角色
# 定义枚举
enum CharacterType {Null, Plant, Zombie}


#region 植物
enum PlantInfoAttribute{
	PlantName,
	CoolTime,		## 植物种植冷却时间
	SunCost,		## 阳光消耗
	PlantScenes,	## 植物场景预加载
	PlantConditionResource,	## 植物种植条件资源预加载
}

enum PlantType {
	Null = 0,
	P001PeaShooterSingle = 1,
	P002SunFlower,
	P003CherryBomb,
	P004WallNut,
	P005PotatoMine,
	P006SnowPea,
	P007Chomper,
	P008PeaShooterDouble,

	P009PuffShroom,
	P010SunShroom,
	P011FumeShroom,
	P012GraveBuster,
	P013HypnoShroom,
	P014ScaredyShroom,
	P015IceShroom,
	P016DoomShroom,

	P017LilyPad,
	P018Squash,
	P019ThreePeater,
	P020TangleKelp,
	P021Jalapeno,
	P022Caltrop,
	P023TorchWood,
	P024TallNut,

	P025SeaShroom,
	P026Plantern,
	P027Cactus,
	P028Blover,
	P029SplitPea,
	P030StarFruit,
	P031Pumpkin,
	P032MagnetShroom,

	P033CabbagePult,
	P034FlowerPot,
	P035CornPult,
	P036CoffeeBean,
	P037Garlic,
	P038UmbrellaLeaf,
	P039MariGold,
	P040MelonPult,

	P041GatlingPea,
	P042TwinSunFlower,
	P043GloomShroom,
	P044Cattail,
	P045WinterMelon,
	P046GoldMagnet,
	P047SpikeRock,
	P048CobCannon,
	P059FirePea = 59,
	P060ElectricPea = 60,
	P061FireMelonPult = 61,
	P062WaterPea = 62,
	P063WaterBasin = 63,

	P049PeaShooterDoubleReverse,

	## 琼浆玉露（自建水系一次性植物）
	P065QiongJiangYuLu = 65,

	## 脉冲黄桃（自建一次性电系植物）
	P066EMPeach = 66,

	## 藕花仙子（自建投手类植物，当前只装待机动画）
	P067LotusFairy = 67,

	## 散弹枪射手（自建普通射手，行为/数值暂完全沿用双发射手，美术走独立副本）
	P068ShotgunShooter = 68,
	P069CoconutCannon = 69,

	## 模仿者
	P999Imitater = 999,
	## 发芽
	P1000Sprout = 1000,
	## 保龄球
	P1001WallNutBowling = 1001,
	P1002WallNutBowlingBomb,
	P1003WallNutBowlingBig,
	}

## 紫卡植物种植前置植物
const AllPrePlantPurple:Dictionary[PlantType, PlantType]= {
	PlantType.P041GatlingPea:PlantType.P008PeaShooterDouble,
	PlantType.P042TwinSunFlower:PlantType.P002SunFlower,
	PlantType.P043GloomShroom:PlantType.P011FumeShroom,
	PlantType.P044Cattail:PlantType.P017LilyPad,
	PlantType.P045WinterMelon:PlantType.P040MelonPult,
	PlantType.P046GoldMagnet:PlantType.P032MagnetShroom,
	PlantType.P047SpikeRock:PlantType.P022Caltrop,
	PlantType.P048CobCannon:PlantType.P035CornPult,
}

const  PlantInfo = {
	PlantType.P001PeaShooterSingle: {
		PlantInfoAttribute.PlantName: "PeaShooterSingle",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 100,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_001_pea_shooter_single.tscn")
		},
	PlantType.P002SunFlower: {
		PlantInfoAttribute.PlantName: "SunFlower",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_002_sun_flower.tscn")
		},
	PlantType.P003CherryBomb: {
		PlantInfoAttribute.PlantName: "CherryBomb",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 150,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_003_cherry_bomb.tscn")
		},
	PlantType.P004WallNut: {
		PlantInfoAttribute.PlantName: "WallNut",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_004_wall_nut.tscn")
		},
	PlantType.P005PotatoMine: {
		PlantInfoAttribute.PlantName: "PotatoMine",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/005_potato_mine.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_005_potato_mine.tscn")
		},
	PlantType.P006SnowPea: {
		PlantInfoAttribute.PlantName: "SnowPea",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 175,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_006_snow_pea.tscn")
		},
	PlantType.P007Chomper: {
		PlantInfoAttribute.PlantName: "Chomper",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 150,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_007_chomper.tscn")
		},
	PlantType.P008PeaShooterDouble: {
		PlantInfoAttribute.PlantName: "PeaShooterDouble",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 200,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_008_pea_shooter_double.tscn")
		},
		#
	PlantType.P009PuffShroom: {
		PlantInfoAttribute.PlantName: "PuffShroom",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 0,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_009_puff.tscn")
		},
	PlantType.P010SunShroom: {
		PlantInfoAttribute.PlantName: "SunShroom",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_010_sun_shroom.tscn")
		},
	PlantType.P011FumeShroom: {
		PlantInfoAttribute.PlantName: "FumeShroom",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 75,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_011_fume_shroom.tscn")
		},
	PlantType.P012GraveBuster: {
		PlantInfoAttribute.PlantName: "GraveBuster",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 75,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/012_grave_buster.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_012_grave_buster.tscn")
		},
	PlantType.P013HypnoShroom: {
		PlantInfoAttribute.PlantName: "HypnoShroom",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 75,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_013_hypno_shroom.tscn")
		},
	PlantType.P014ScaredyShroom: {
		PlantInfoAttribute.PlantName: "ScaredyShroom",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_014_scaredy_shroom.tscn")
		},
	PlantType.P015IceShroom: {
		PlantInfoAttribute.PlantName: "IceShroom",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 75,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_015_ice_shroom.tscn")
		},
	PlantType.P016DoomShroom: {
		PlantInfoAttribute.PlantName: "DoomShroom",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_016_doom_shroom.tscn")
		},
	PlantType.P017LilyPad: {
		PlantInfoAttribute.PlantName: "LilyPad",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/017_lily_pad.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_017_lily_pad.tscn")
		},
	PlantType.P018Squash: {
		PlantInfoAttribute.PlantName: "Squash",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_018_squash.tscn")
		},
	PlantType.P019ThreePeater: {
		PlantInfoAttribute.PlantName: "ThreePeater",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 325,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_019_three_peater.tscn")
		},
	PlantType.P020TangleKelp: {
		PlantInfoAttribute.PlantName: "TangleKelp",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/020_tanglekelp.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_020_tanglekelp.tscn")
		},
	PlantType.P021Jalapeno: {
		PlantInfoAttribute.PlantName: "Jalapeno",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_021_jalapeno.tscn")
		},
	PlantType.P022Caltrop: {
		PlantInfoAttribute.PlantName: "Caltrop",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/022_caltrop.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_022_caltrop.tscn")
		},
	PlantType.P023TorchWood: {
		PlantInfoAttribute.PlantName: "TorchWood",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 175,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_023_torch_wood.tscn")
		},
	PlantType.P024TallNut: {
		PlantInfoAttribute.PlantName: "TallNut",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 175,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_024_tall_nut.tscn")
		},

	PlantType.P025SeaShroom: {
		PlantInfoAttribute.PlantName: "SeaShroom",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 0,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/020_tanglekelp.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_025_sea_shroom.tscn")
		},
	PlantType.P026Plantern: {
		PlantInfoAttribute.PlantName: "Plantern",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_026_plantern.tscn")
		},
	PlantType.P027Cactus: {
		PlantInfoAttribute.PlantName: "Cactus",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_027_cactus.tscn")
		},
	PlantType.P028Blover: {
		PlantInfoAttribute.PlantName: "Blover",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 100,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_028_blover.tscn")
		},
	PlantType.P029SplitPea: {
		PlantInfoAttribute.PlantName: "SplitPea",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_029_split_pea.tscn")
		},
	PlantType.P030StarFruit: {
		PlantInfoAttribute.PlantName: "StarFruit",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_030_star_fruit.tscn")
		},
	PlantType.P031Pumpkin: {
		PlantInfoAttribute.PlantName: "Pumpkin",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/031_Pumpkin.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_031_pumpkin.tscn")
		},
	PlantType.P032MagnetShroom: {
		PlantInfoAttribute.PlantName: "MagnetShroom",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 100,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_032_magnet_shroom.tscn")
		},

	PlantType.P033CabbagePult: {
		PlantInfoAttribute.PlantName: "CabbagePult",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 100,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_033_cabbage_pult.tscn")
		},
	PlantType.P034FlowerPot: {
		PlantInfoAttribute.PlantName: "FlowerPot",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/034_flower_pot.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_034_flower_pot.tscn")
		},
	PlantType.P035CornPult: {
		PlantInfoAttribute.PlantName: "CornPult",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_035_corn_pult.tscn")
		},
	PlantType.P036CoffeeBean: {
		PlantInfoAttribute.PlantName: "CoffeeBean",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 75,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/036_coffee_bean.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_036_coffee_bean.tscn")
		},
	PlantType.P037Garlic: {
		PlantInfoAttribute.PlantName: "Garlic",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_037_garlic.tscn")
		},
	PlantType.P038UmbrellaLeaf: {
		PlantInfoAttribute.PlantName: "UmbrellaLeaf",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 100,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_038_umbrella_leaf.tscn")
		},
	PlantType.P039MariGold: {
		PlantInfoAttribute.PlantName: "MariGold",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_039_mari_gold.tscn")
		},
	PlantType.P040MelonPult: {
		PlantInfoAttribute.PlantName: "MelonPult",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 300,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_040_melon_pult.tscn")
		},

	PlantType.P041GatlingPea: {
		PlantInfoAttribute.PlantName: "GatlingPea",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 250,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_purple.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_041_gatling_pea.tscn")
		},

	PlantType.P042TwinSunFlower: {
		PlantInfoAttribute.PlantName: "TwinSunFlower",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 150,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_purple.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_042_twin_sun_flower.tscn")
		},

	PlantType.P043GloomShroom: {
		PlantInfoAttribute.PlantName: "GloomShroom",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 150,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_purple.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_043_gloom_shroom.tscn")
		},

	PlantType.P044Cattail: {
		PlantInfoAttribute.PlantName: "Cattail",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 225,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/044_cattail.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_044_cattail.tscn")
		},

	PlantType.P045WinterMelon: {
		PlantInfoAttribute.PlantName: "WinterMelon",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 200,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_purple.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_045_winter_melon.tscn")
		},

	PlantType.P046GoldMagnet: {
		PlantInfoAttribute.PlantName: "GoldMagnet",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_purple.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_046_gold_magnet.tscn")
		},

	PlantType.P047SpikeRock: {
		PlantInfoAttribute.PlantName: "SpikeRock",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_purple.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_047_spike_rock.tscn")
		},

	PlantType.P048CobCannon: {
		PlantInfoAttribute.PlantName: "CobCannon",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 500,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/048_cob_cannon.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_048_cob_cannon.tscn")
		},

	PlantType.P049PeaShooterDoubleReverse: {
		PlantInfoAttribute.PlantName: "PeaShooterDoubleReverse",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 200,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_049_pea_shooter_double_reverse.tscn")
		},
	
	PlantType.P059FirePea: {
		PlantInfoAttribute.PlantName: "FirePea",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 200,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_059_fire_pea.tscn")
		},

	PlantType.P061FireMelonPult: {
		PlantInfoAttribute.PlantName: "FireMelonPult",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 300,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_061_fire_melon_pult.tscn")
		},
	PlantType.P060ElectricPea: {
		PlantInfoAttribute.PlantName: "ElectricPea",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 225,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_060_electric_pea.tscn")
		},
	PlantType.P062WaterPea: {
		PlantInfoAttribute.PlantName: "WaterPea",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 125,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_062_water_pea.tscn")
		},

	PlantType.P063WaterBasin: {
		PlantInfoAttribute.PlantName: "WaterBasin",
		PlantInfoAttribute.CoolTime: 20.0,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource:preload("res://resources/character_resource/plant_condition/063_water_basin.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_063_water_basin.tscn")
		},

	## 琼浆玉露（自建）：水系一次性植物，行为暂沿用樱桃炸弹
	PlantType.P065QiongJiangYuLu: {
		PlantInfoAttribute.PlantName: "QiongJiangYuLu",
		PlantInfoAttribute.CoolTime: 20.0,
		PlantInfoAttribute.SunCost: 25,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_064_qiongjiang_yulu.tscn")
		},

	## 脉冲黄桃（自建）：一次性电系植物，目前只播动画、不做伤害结算
	PlantType.P066EMPeach: {
		PlantInfoAttribute.PlantName: "EMPeach",
		PlantInfoAttribute.CoolTime: 30.0,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_066_em_peach.tscn")
		},

	## 藕花仙子（自建投手类植物）：第一步只播待机动画，不发射子弹
	PlantType.P067LotusFairy: {
		PlantInfoAttribute.PlantName: "LotusFairy",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 300,
		## 14 = 草地2 + 花盆4 + 水8（**不含 16 睡莲**）：直接种水里，但莲叶上不能种
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/067_lotus_fairy.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_067_lotus_fairy.tscn")
		},

	## 散弹枪射手（自建）：攻击、伤害、大招完全沿用双发射手，只换了美术素材目录
	PlantType.P068ShotgunShooter: {
		PlantInfoAttribute.PlantName: "ShotgunShooter",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 200,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_068_shotgun_shooter.tscn")
		},

	PlantType.P069CoconutCannon: {
		PlantInfoAttribute.PlantName: "CoconutCannon",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 400,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_069_coconut_cannon.tscn")
		},

	## 模仿者
	PlantType.P999Imitater:{
		PlantInfoAttribute.PlantName: "Imitater",
		PlantInfoAttribute.CoolTime: 50.0,
		PlantInfoAttribute.SunCost: 0,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/999_imitater.tres"),
		PlantInfoAttribute.PlantScenes :  preload("res://scenes/character/plant/plant_999_imitater.tscn")
		},


	## 发芽
	PlantType.P1000Sprout:{
		PlantInfoAttribute.PlantName: "Sprout",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes :  preload("res://scenes/character/plant/plant_1000_sprout.tscn")
		},

	## 保龄球
	PlantType.P1001WallNutBowling: {
		PlantInfoAttribute.PlantName: "WallNutBowling",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes :  preload("res://scenes/character/plant/plant_1001_wall_nut_bowling.tscn")
		},
	PlantType.P1002WallNutBowlingBomb: {
		PlantInfoAttribute.PlantName: "WallNutBowlingBomb",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource :  preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes :  preload("res://scenes/character/plant/plant_1002_wall_nut_bowling.tscn")
		},
	PlantType.P1003WallNutBowlingBig: {
		PlantInfoAttribute.PlantName: "WallNutBowlingBig",
		PlantInfoAttribute.CoolTime: 7.5,
		PlantInfoAttribute.SunCost: 50,
		PlantInfoAttribute.PlantConditionResource : preload("res://resources/character_resource/plant_condition/000_common_plant_land.tres"),
		PlantInfoAttribute.PlantScenes : preload("res://scenes/character/plant/plant_1003_wall_nut_bowling.tscn")
		},
}

## 植物在格子中的位置
enum PlacePlantInCell{
	Norm,	## 普通位置
	Shell,	## 保护壳位置
	Down,	## 花盆（睡莲）位置
	Float,	## 漂浮位置
	Imitater,## 模仿者位置
}

## 获取植物属性方法
func get_plant_info(plant_type:PlantType, info_attribute:PlantInfoAttribute):
	if plant_type == PlantType.Null:
		print("warning:获取空植物信息")
		return null
	var curr_plant_info = PlantInfo[plant_type]
	return curr_plant_info[info_attribute]

#endregion

#region 僵尸
enum ZombieType {
	Null = 0,

	Z001Norm = 1,
	Z002Flag,
	Z003Cone,
	Z004PoleVaulter,
	Z005Bucket,

	Z006Paper,
	Z007ScreenDoor,
	Z008Football,
	Z009Jackson,
	Z010Dancer,

	Z011Duckytube,
	Z012Snorkle,
	Z013Zamboni,
	Z014Bobsled,
	Z015Dolphinrider,

	Z016Jackbox,
	Z017Balloon,
	Z018Digger,
	Z019Pogo,
	Z020Yeti,

	Z021Bungi,
	Z022Ladder,
	Z023Catapult,
	Z024Gargantuar,
	Z025Imp,

	Z026Boss = 26,	## 僵王博士：只在博士关卡由 ZombieManager 直接实例化，不进自然刷怪

	Z1001BobsledSingle=1001,	## 单个雪橇车僵尸
	}

## 僵尸行类型
enum ZombieRowType{
	Land,
	Pool,
	Both,
}

## 僵尸信息属性
enum ZombieInfoAttribute{
	ZombieName,
	CoolTime,		## 僵尸冷却时间
	SunCost,		## 阳光消耗
	ZombieScenes,	## 植物场景预加载
	ZombieRowType,	## 僵尸行类型
	ZombieScenePath,	## 场景路径（仅用于无法 preload 的僵尸，取用时走 get_zombie_scene）
}

## 僵尸信息
const ZombieInfo = {
	ZombieType.Z001Norm:{
		ZombieInfoAttribute.ZombieName: "ZombieNorm",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 50,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_001_norm.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},
	ZombieType.Z002Flag:{
		ZombieInfoAttribute.ZombieName: "ZombieFlag",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 50,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_002_flag.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},
	ZombieType.Z003Cone:{
		ZombieInfoAttribute.ZombieName: "ZombieCone",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 75,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_003_cone.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},
	ZombieType.Z004PoleVaulter:{
		ZombieInfoAttribute.ZombieName: "ZombiePoleVaulter",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 75,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_004_pole_vaulter.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z005Bucket:{
		ZombieInfoAttribute.ZombieName: "ZombieBucket",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 125,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_005_bucket.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},

	ZombieType.Z006Paper:{
		ZombieInfoAttribute.ZombieName: "ZombiePaper",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 125,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_006_paper.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z007ScreenDoor:{
		ZombieInfoAttribute.ZombieName: "ZombieScreenDoor",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 125,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_007_screendoor.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z008Football:{
		ZombieInfoAttribute.ZombieName: "ZombieFootball",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 175,
		ZombieInfoAttribute.ZombieScenes: preload("res://scenes/character/zombie/zombie_008_football.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z009Jackson:{
		ZombieInfoAttribute.ZombieName: "ZombieJackson",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 300,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_009_jackson.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z010Dancer:{
		ZombieInfoAttribute.ZombieName: "ZombieDancer",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 50,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_010_dancer.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z011Duckytube:{
		ZombieInfoAttribute.ZombieName: "ZombieDuckytube",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 50,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_011_duckytube.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},
	ZombieType.Z012Snorkle:{
		ZombieInfoAttribute.ZombieName: "ZombieSnorkle",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 75,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_012_snorkle.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Pool
	},
	ZombieType.Z013Zamboni:{
		ZombieInfoAttribute.ZombieName: "ZombieZamboni",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 250,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_013_zamboni.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z014Bobsled:{
		ZombieInfoAttribute.ZombieName: "ZombieBobsled",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 200,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_014_bobsled.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z015Dolphinrider:{
		ZombieInfoAttribute.ZombieName: "ZombieDolphinrider",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 150,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_015_dolphinrider.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Pool
	},
	ZombieType.Z016Jackbox:{
		ZombieInfoAttribute.ZombieName: "ZombieJackbox",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 75,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_016_jackbox.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z017Balloon:{
		ZombieInfoAttribute.ZombieName: "ZombieBallon",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 75,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_017_balloon.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},
	ZombieType.Z018Digger:{
		ZombieInfoAttribute.ZombieName: "ZombieDigger",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 125,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_018_digger.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z019Pogo:{
		ZombieInfoAttribute.ZombieName: "ZombiePogo",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 125,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_019_pogo.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z020Yeti:{
		ZombieInfoAttribute.ZombieName: "ZombieYeti",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 100,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_020_yeti.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z021Bungi:{
		ZombieInfoAttribute.ZombieName: "ZombieBungi",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 125,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_021_bungi.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},
	ZombieType.Z022Ladder:{
		ZombieInfoAttribute.ZombieName: "ZombieLadder",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 150,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_022_ladder.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z023Catapult:{
		ZombieInfoAttribute.ZombieName: "ZombieCatapult",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 200,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_023_catapult.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z024Gargantuar:{
		ZombieInfoAttribute.ZombieName: "ZombieGargantuar",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 300,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_024_gargantuar.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
	ZombieType.Z025Imp:{
		ZombieInfoAttribute.ZombieName: "ZombieImp",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 50,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_025_imp.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},

	## 僵王博士（仅图鉴展示用；实际出战由 ZombieManager 直接 load 场景，不经本表）
	## 🔴 它的脚本是 ZB000Base（继承 Character000Base），没有 init_zombie，
	##    展示时必须设 character_init_type = IsShow 让它走 ready_show()。
	## 🔴 也正因为 z_b_001_doctor.gd 在类型标注里直接引用了 Global.MainScenes，
	##    这里不能 preload（会和 global.gd 形成循环引用），只能存路径、用时 load()。
	ZombieType.Z026Boss:{
		ZombieInfoAttribute.ZombieName: "ZombieBoss",
		## 僵王卡是全游戏唯一会真扣费的僵尸卡：SunCost 决定卡面阳光与放下时的扣费，
		## CoolTime 决定放下后卡片的冷却秒数（其他僵尸卡在 Card.card_cool() 里被跳过冷却，
		## 僵王是例外，走正常冷却条）。
		ZombieInfoAttribute.CoolTime: 30.0,
		ZombieInfoAttribute.SunCost: 1000,
		ZombieInfoAttribute.ZombieScenePath: "res://scenes/character/zombie_boss/zombie_boss_001_doctor.tscn",
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Both
	},

	## 单独雪橇僵尸
	ZombieType.Z1001BobsledSingle:{
		ZombieInfoAttribute.ZombieName: "ZombieBobsledSingle",
		ZombieInfoAttribute.CoolTime: 0.0,
		ZombieInfoAttribute.SunCost: 50,
		ZombieInfoAttribute.ZombieScenes:preload("res://scenes/character/zombie/zombie_1001_bobsled_signle.tscn"),
		ZombieInfoAttribute.ZombieRowType:ZombieRowType.Land
	},
}

## 获取僵尸属性方法
func get_zombie_info(zombie_type:ZombieType, info_attribute:ZombieInfoAttribute):
	if zombie_type == 0:
		print("warning: 获取空僵尸信息")
		return null
	var curr_zombie_info = ZombieInfo[zombie_type]
	return curr_zombie_info[info_attribute]

## 获取僵尸场景。绝大多数僵尸在 ZombieInfo 里是 preload 好的，
## 只有无法 preload 的（僵王：脚本类型标注直接依赖 Global，preload 会循环引用）存的是路径。
func get_zombie_scene(zombie_type:ZombieType) -> PackedScene:
	var curr_zombie_info:Dictionary = ZombieInfo[zombie_type]
	if curr_zombie_info.has(ZombieInfoAttribute.ZombieScenePath):
		return load(curr_zombie_info[ZombieInfoAttribute.ZombieScenePath])
	return curr_zombie_info[ZombieInfoAttribute.ZombieScenes]

#endregion



#endregion

#region 罐子
## 罐子类型
enum E_PotType{
	Random,	## 随机罐子
	Plant,	## 植物罐子
	Zombie,	## 僵尸罐子
}


#endregion

#region 子弹种类
## 伤害种类
## 普通，穿透，真实
enum AttackMode {
	Norm, 			## 正常 按顺序对二类防具、一类防具、本体造成伤害
	Penetration, 	## 穿透 对二类防具造成伤害同时对一类防具造成伤害
	Real,			## 真实 不对二类防具造成伤害，直接对一类防具造成伤害
	BowlingFront,		## 保龄球正面
	BowlingSide,		## 保龄球侧面
	Hammer,			## 锤子

	}

enum BulletType{
	Null = 0,

	Bullet001Pea = 1,			## 豌豆
	Bullet002PeaSnow,		## 寒冰豌豆
	Bullet003Puff,			## 小喷孢子
	Bullet004Fume,			## 大喷孢子
	Bullet005PuffLongTime,	## 胆小菇孢子（和小喷孢子一样，不过修改存在持续距离）
	Bullet006PeaFire,		## 火焰豌豆
	Bullet007Cactus,		## 仙人掌尖刺
	Bullet008Star,			## 星星子弹

	Bullet009Cabbage,		## 卷心菜
	Bullet010Corn,			## 玉米
	Bullet011Butter,		## 黄油
	Bullet012Melon,			## 西瓜

	Bullet013Basketball,	## 篮球

	Bullet014CattailBullet,	## 香蒲子弹
	Bullet015WinterMelon,	## 冰瓜子弹

	Bullet016CobCannon,	## 冰瓜子弹
	Bullet017FireMelon,	## 火西瓜子弹
	Bullet018ElectricPea,	## 电豌豆子弹
	Bullet019WaterPea,	## 水豌豆子弹

	Bullet020LotusOrb,	## 藕花仙子的水球（抛物线）
	Bullet021Coconut,

}

const BulletTypeMap := {
	BulletType.Bullet001Pea : preload("res://scenes/bullet/bullet_001_pea.tscn"),
	BulletType.Bullet002PeaSnow : preload("res://scenes/bullet/bullet_002_pea_snow.tscn"),
	BulletType.Bullet003Puff : preload("res://scenes/bullet/bullet_003_puff.tscn"),
	BulletType.Bullet004Fume : preload("res://scenes/bullet/bullet_004_fume.tscn"),
	BulletType.Bullet005PuffLongTime : preload("res://scenes/bullet/bullet_005_puff_long_time.tscn"),
	BulletType.Bullet006PeaFire : preload("res://scenes/bullet/bullet_006_pea_fire.tscn"),
	BulletType.Bullet007Cactus : preload("res://scenes/bullet/bullet_007_cactus.tscn"),
	BulletType.Bullet008Star : preload("res://scenes/bullet/bullet_008_star.tscn"),

	BulletType.Bullet009Cabbage :preload("res://scenes/bullet/bullet_009_cabbage.tscn"),
	BulletType.Bullet010Corn :preload("res://scenes/bullet/bullet_010_corn.tscn"),
	BulletType.Bullet011Butter :preload("res://scenes/bullet/bullet_011_butter.tscn"),
	BulletType.Bullet012Melon :preload("res://scenes/bullet/bullet_012_melon.tscn"),

	BulletType.Bullet013Basketball :preload("res://scenes/bullet/bullet_013_basketball.tscn"),

	BulletType.Bullet014CattailBullet :preload("res://scenes/bullet/bullet_014_cattail_bullet.tscn"),
	BulletType.Bullet015WinterMelon :preload("res://scenes/bullet/bullet_015_winter_melon.tscn"),

	BulletType.Bullet016CobCannon :preload("res://scenes/bullet/bullet_016_cob_cannon.tscn"),
	BulletType.Bullet017FireMelon :preload("res://scenes/bullet/bullet_017_fire_melon.tscn"),
	BulletType.Bullet018ElectricPea :preload("res://scenes/bullet/bullet_018_electric_pea.tscn"),
	BulletType.Bullet019WaterPea :preload("res://scenes/bullet/bullet_019_water_pea.tscn"),
	BulletType.Bullet020LotusOrb :preload("res://scenes/bullet/bullet_020_lotus_orb.tscn"),
	BulletType.Bullet021Coconut :preload("res://scenes/bullet/bullet_021_coconut.tscn"),
}

## 获取子弹场景方法
func get_bullet_scenes(bullet_type:BulletType) -> PackedScene:
	return BulletTypeMap.get(bullet_type)

#endregion

#region 铁器种类、磁力菇与铁器僵尸交互使用

## 铁器种类
enum IronType{
	Null,		## 没有铁器
	IronArmor1,	## 一类铁器防具
	IronArmor2,	## 二类铁器防具
	IronItem,	## 铁器道具
}
#endregion

#endregion


#endregion

#region 主游戏场景相关
#region 场景树暂停
## 游戏暂停因素
enum E_PauseFactor{
	Menu,			## 菜单
	GameOver,		## 游戏结束
	ReChooseCard,	## 重新选卡
	PauseButton,	## 关卡左下角暂停按钮
	DamageStats,	## 伤害统计结算面板
}

var curr_pause_factor: Dictionary = {
}

func _update_pause_state():
	get_tree().paused = curr_pause_factor.values().any(func(v): return v)
	if get_tree().paused:
		print("暂停游戏")
	else:
		print("继续游戏")

## 开始场景树暂停
func start_tree_pause(pause_factor: E_PauseFactor):
	curr_pause_factor[pause_factor] = true
	_update_pause_state()

## 结束场景树暂停
func end_tree_pause(pause_factor: E_PauseFactor):
	curr_pause_factor[pause_factor] = false
	_update_pause_state()


## 清除所有暂停因素
func end_tree_pause_clear_all_pause_factors():
	curr_pause_factor.clear()
	_update_pause_state()

#endregion

#region 场景
## 加载场景
enum MainScenes{
	MainGameFront,
	MainGameBack,
	MainGameRoof,

	StartMenu = 100,
	ChooseLevelAdventure,
	ChooseLevelMiniGame,
	ChooseLevelPuzzle,
	ChooseLevelSurvival,
	ChooseLevelCustom,

	Garden = 200,
	Almanac,
	Store,

	Null = 999,
}

var MainScenesMap = {
	MainScenes.MainGameFront: "res://scenes/main/MainGame01Front.tscn",
	MainScenes.MainGameBack: "res://scenes/main/MainGame02Back.tscn",
	MainScenes.MainGameRoof: "res://scenes/main/MainGame03Roof.tscn",

	MainScenes.StartMenu: "res://scenes/main/01StartMenu.tscn",
	MainScenes.ChooseLevelAdventure: "res://scenes/main/02AdventureChooesLevel.tscn",
	MainScenes.ChooseLevelMiniGame: "res://scenes/main/03MiniGameChooesLevel.tscn",
	MainScenes.ChooseLevelPuzzle: "res://scenes/main/04PuzzleChooesLevel.tscn",
	MainScenes.ChooseLevelSurvival: "res://scenes/main/05SurvivalChooesLevel.tscn",
	MainScenes.ChooseLevelCustom: "res://scenes/main/06CustomChooesLevel.tscn",

	MainScenes.Garden: "res://scenes/main/10Garden.tscn",
	MainScenes.Almanac: "res://scenes/main/11Almanac.tscn",
	MainScenes.Store: "res://scenes/main/12Store.tscn",
}

## 场景僵尸的行类型
const ZombieRowTypewithMainScenesMap:Dictionary = {
	MainScenes.MainGameFront:ZombieRowType.Land,
	MainScenes.MainGameBack:ZombieRowType.Both,
	MainScenes.MainGameRoof:ZombieRowType.Land,
}

#endregion

#region 僵尸刷怪限制
## 僵尸行类型可以自然刷新的僵尸白名单
var whitelist_refresh_zombie_types_with_zombie_row_type:Dictionary[ZombieRowType, Array] = {}

## 蹦极僵尸可以选择,选择后自动更新删除,修改游戏参数的is_bungi值
## 自然刷怪出现的僵尸黑名单类型(null, 旗帜, 鸭子, 伴舞, 小鬼, 滑雪单人)
var blacklist_refresh_zombie_types:Array[ZombieType] = [
	ZombieType.Null,
	ZombieType.Z002Flag,
	ZombieType.Z011Duckytube,
	ZombieType.Z010Dancer,
	ZombieType.Z025Imp,
	ZombieType.Z1001BobsledSingle,
	ZombieType.Z026Boss,
]

## 获取僵尸行类型对应的 僵尸刷新白名单
func get_whitelist_refresh_zombie_types_on_zombie_row_type(curr_zombie_row_type:ZombieRowType) -> Array[ZombieType]:
	var curr_whitelist_refresh_zombie_types:Array[ZombieType] = []
	for zombie_type in ZombieType.values():
		## 僵尸类型不能刷新
		if blacklist_refresh_zombie_types.has(zombie_type):
			continue

		## 满足当前场景的僵尸行类型
		if curr_zombie_row_type == ZombieRowType.Both:
			curr_whitelist_refresh_zombie_types.append(zombie_type)
		else:
			var zombie_row_type:ZombieRowType = get_zombie_info(zombie_type, ZombieInfoAttribute.ZombieRowType)
			if zombie_row_type == ZombieRowType.Both:
				curr_whitelist_refresh_zombie_types.append(zombie_type)
			elif zombie_row_type == curr_zombie_row_type:
				curr_whitelist_refresh_zombie_types.append(zombie_type)

	return curr_whitelist_refresh_zombie_types

## 更新自然刷怪僵尸白名单
func update_whitelist_refresh_zombie_types_with_zombie_row_type():
	whitelist_refresh_zombie_types_with_zombie_row_type.clear()
	for curr_zombie_row_type in ZombieRowType.values():
		whitelist_refresh_zombie_types_with_zombie_row_type[curr_zombie_row_type] = get_whitelist_refresh_zombie_types_on_zombie_row_type(curr_zombie_row_type)


#endregion

#region 植物罐子刷新限制
## 随机罐子刷新的植物白名单
var whitelist_plant_types_with_pot:Array[PlantType] = []
## 罐子模式无冷却植物卡牌类型
var zero_cd_plnat_card_type_on_pot_mode: Array =[
	PlantType.P017LilyPad,
	PlantType.P034FlowerPot,
	PlantType.P036CoffeeBean,
]


## 随机罐子刷新的植物黑名单类型(null等)
var blacklist_plant_types_with_pot:Array[PlantType] = [
	PlantType.Null,
	PlantType.P036CoffeeBean,
	PlantType.P999Imitater,
	PlantType.P1000Sprout,
]
## 随机罐子刷新的僵尸黑名单,白名单使用自然刷怪白名单
var blacklist_zombie_types_with_pot:Array[ZombieType] = [
	ZombieType.Null,
	ZombieType.Z011Duckytube,
]

## 更新随机罐子刷新白名单
func update_whitelist_plant_types_with_pot():
	whitelist_plant_types_with_pot.clear()
	for plant_type in PlantType.values():
		if blacklist_plant_types_with_pot.has(plant_type):
			continue
		else:
			whitelist_plant_types_with_pot.append(plant_type)

#endregion

#endregion
