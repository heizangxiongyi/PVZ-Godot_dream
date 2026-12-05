extends PanelContainer
class_name CardSlotConveyorBelt
"""
先根据植物和僵尸的权重,随机选取生成植物还是生成僵尸
在使用随机池生成对应的卡片
"""

@onready var conveyor_belt_gear: ConveyorBeltGear = $ConveyorBeltGear
@onready var new_card_area: Panel = $NewCardArea
@onready var create_new_card_timer: Timer = $CreateNewCardTimer

var curr_cards :Array[Card] = []

@export_group("传送带参数")
## 最大卡片数量，固定10个
@export var num_card_max :int = 10
## 每张卡片最终目标位置x,从0开始隔50像素个，ready函数中自动生成
var all_card_pos_x_target :Array[float] = []
## 卡片移动速度
@export var conveyor_velocity :float = 30
## 卡片生成时间
@export var create_new_card_cd :float = 5

#region 随机生成卡片相关
@onready var card_random_pool: CardRandomPool = $CardRandomPool
## 按顺序出现的卡片植物
var card_order_plant:Dictionary[int, Global.PlantType] = {}
## 按顺序出现的卡片僵尸(若重复,则使用植物的卡片)
var card_order_zombie:Dictionary[int, Global.ZombieType] = {}
## 当前生成的卡片总数量
var all_num_card :int = 0
var doctor_battle := false
var last_random_plant := Global.PlantType.Null
## 博士关卡的开局指定卡由传送带逐张送入，而不是初始化时直接铺在卡槽里。
var initial_cards_remaining := 0
## 开局固定卡发完之后，还要发几张「只可能是投手」的卡（见 ResourceLevelData.doctor_opening_pult_count）。
## 🔴 只递减到 0 为止，之后完全交给 _pick_doctor_battle_plant 的加权随机。
var opening_pult_remaining := 0
## 投手三兄弟：卷心菜 / 玉米 / 西瓜。开局保底只在这三个里抽（花盆、辣椒、冰蘑菇都不给）。
const OPENING_PULT_TYPES: Array[Global.PlantType] = [
	Global.PlantType.P033CabbagePult,
	Global.PlantType.P035CornPult,
	Global.PlantType.P040MelonPult,
]
const DOCTOR_INITIAL_CARD_FIRST_DELAY := 0.5
const DOCTOR_INITIAL_CARD_INTERVAL := 3.5
#endregion

## 是否正在运行中
var is_working:= false
## 创建新卡片倍率
var create_new_card_speed:float
## 卡片种植完成后信号，计时器判断是否重启
signal signal_card_end


#region 初始化

func _ready() -> void:
	_init_card_position_x()

## 初始化传送带卡片最终位置
func _init_card_position_x():
	for i in range(num_card_max):
		all_card_pos_x_target.append(0 + i * 50)
	print("传送带每张卡片的位置：",all_card_pos_x_target)

## 管理器初始化调用
func init_card_slot_conveyor_belt(game_para:ResourceLevelData):
	var card_random_pool_init_para = {
		CardRandomPool.E_CardRandomPoolInitParaAttr.AllCardPlantProbability: game_para.all_card_plant_type_probability,
		CardRandomPool.E_CardRandomPoolInitParaAttr.AllCardZombieProbability: game_para.all_card_zombie_type_probability,
	}
	print("传送带卡槽初始化随机卡片生成器")
	card_random_pool.init_card_random_pool(card_random_pool_init_para)

	doctor_battle = game_para.doctor_battle
	self.card_order_plant = game_para.card_order_plant
	self.card_order_zombie = game_para.card_order_zombie
	self.create_new_card_speed = game_para.create_new_card_speed
	## 固定卡之后的投手保底张数（只对博士关卡有意义）
	opening_pult_remaining = game_para.doctor_opening_pult_count if doctor_battle else 0
	## 修改倍率
	create_new_card_cd = create_new_card_cd / create_new_card_speed
	create_new_card_timer.wait_time = create_new_card_cd

	await get_tree().process_frame
	var initial_count := clampi(game_para.conveyor_initial_card_count, 0, num_card_max)
	if doctor_battle:
		initial_cards_remaining = initial_count
	else:
		for index in range(initial_count):
			_create_new_card()
			if initial_count > 1:
				curr_cards[index].position.x = all_card_pos_x_target[index]

#endregion

func _process(delta: float) -> void:
	if is_working:
		## 更新卡片位置
		for i in curr_cards.size():
			if curr_cards[i].position.x > all_card_pos_x_target[i]:
				curr_cards[i].position.x-= delta * conveyor_velocity
			elif curr_cards[i].position.x == all_card_pos_x_target[i]:
				continue
			else:
				curr_cards[i].position.x = all_card_pos_x_target[i]

#region 卡片生成相关
## 卡片种植完成后
func card_use_end(card:Card):
	curr_cards.erase(card)
	card.queue_free()
	signal_card_end.emit()

func _on_create_new_card_timer_timeout() -> void:
	if doctor_battle:
		if initial_cards_remaining > 0:
			_create_new_card()
			initial_cards_remaining -= 1
			if initial_cards_remaining > 0:
				create_new_card_timer.start(DOCTOR_INITIAL_CARD_INTERVAL)
			else:
				create_new_card_timer.start(10.0)
			return
		var count := curr_cards.size()
		var wait_seconds := 3.5
		if count > 8:
			wait_seconds = 8.75
		elif count > 6:
			wait_seconds = 4.37
		elif count > 4:
			wait_seconds = 3.71
		create_new_card_timer.start(wait_seconds)
		if count >= num_card_max:
			return
	_create_new_card()

## 生成一张新卡片
func _create_new_card():
	if curr_cards.size() >= num_card_max:
		create_new_card_timer.stop()
		await signal_card_end
		create_new_card_timer.start()
	var new_card_prefabs:Card
	if card_order_plant.has(all_num_card):
		new_card_prefabs = AllCards.all_plant_card_prefabs[card_order_plant[all_num_card]]
	elif card_order_zombie.has(all_num_card):
		new_card_prefabs = AllCards.all_zombie_card_prefabs[card_order_zombie[all_num_card]]
	elif doctor_battle:
		## 前几张固定卡发完后的「投手保底」阶段：只给投手，先把进攻阵容立起来。
		if opening_pult_remaining > 0:
			opening_pult_remaining -= 1
			last_random_plant = _pick_opening_pult()
		else:
			last_random_plant = _pick_doctor_battle_plant()
		new_card_prefabs = AllCards.all_plant_card_prefabs[last_random_plant]
	else:
		new_card_prefabs = card_random_pool.get_random_card()
	var new_card = new_card_prefabs.duplicate()
	new_card_area.add_child(new_card)
	new_card.card_init_conveyor_belt()
	new_card.position = Vector2(new_card_area.size.x, 0)
	#print(new_card_area.size)
	curr_cards.append(new_card)
	new_card.signal_card_use_end.connect(card_use_end.bind(new_card))
	var card_bg:TextureRect = new_card.get_node("CardBg")
	card_bg.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED

	all_num_card += 1


## 开局投手保底阶段：只在卷心菜 / 玉米 / 西瓜里按关卡基础权重抽。
## 和 _pick_doctor_battle_plant 的三点区别：
##   ① 花盆、辣椒、冰蘑菇直接剔除 —— 这一段就是要投手；
##   ② 不做「空花盆少就削减投手权重」的惩罚 —— 开局正是要把空盆填满的时候；
##   ③ 不做「花盆库存衰减」那套。
## 只保留一条防堆积：同款已经躺在传送带上 ≥2 张时权重压到 1，避免连出四张一样的。
func _pick_opening_pult() -> Global.PlantType:
	var card_counts: Dictionary = {}
	for card in curr_cards:
		var t: int = int(card.card_plant_type)
		card_counts[t] = int(card_counts.get(t, 0)) + 1

	var weights: Dictionary = {}
	var total_weight := 0
	for plant_type in OPENING_PULT_TYPES:
		var weight: int = int(card_random_pool.all_card_plant_type_probability.get(plant_type, 0))
		if weight <= 0:
			continue
		if int(card_counts.get(plant_type, 0)) >= 2:
			weight = 1
		elif plant_type == last_random_plant:
			@warning_ignore("integer_division")
			weight /= 2
		weights[plant_type] = weight
		total_weight += weight

	## 关卡没给这三种配权重时兜底给卷心菜，保证「保底」真的保得住
	if total_weight <= 0:
		return Global.PlantType.P033CabbagePult

	var draw := randi_range(1, total_weight)
	for plant_type in weights:
		draw -= weights[plant_type]
		if draw <= 0:
			return plant_type
	return Global.PlantType.P033CabbagePult


func _pick_doctor_battle_plant() -> Global.PlantType:
	var pot_type := Global.PlantType.P034FlowerPot
	var pot_count := 0
	var empty_pots := 0
	var card_counts: Dictionary = {}
	for card in curr_cards:
		var plant_type := card.card_plant_type
		card_counts[plant_type] = int(card_counts.get(plant_type, 0)) + 1
	var game := Global.main_game
	for row in game.plant_cell_manager.all_plant_cells:
		for cell: PlantCell in row:
			# 格子可能还保留已被偷走或销毁的花盆引用，先检查再读取。
			var pot_reference: Variant = cell.plant_in_cell.get(Global.PlacePlantInCell.Down)
			if not is_instance_valid(pot_reference):
				continue
			var pot := pot_reference as Plant000Base
			if pot == null or pot.plant_type != pot_type or pot.is_death or pot.is_queued_for_deletion():
				continue
			pot_count += 1
			var occupant: Variant = cell.plant_in_cell.get(Global.PlacePlantInCell.Norm)
			if not is_instance_valid(occupant) or occupant.is_death or occupant.is_queued_for_deletion():
				empty_pots += 1

	var dropping_rv := false
	var doctor := game.zombie_manager.doctor
	if is_instance_valid(doctor):
		var throw_state = doctor.state_machine.get_node("ThrowRV")
		var throw_phase = throw_state.get_node("StateMachine").current_state
		dropping_rv = doctor.state_machine.current_state == throw_state and is_instance_valid(throw_phase) and throw_phase.name == &"Execute"

	var weights: Dictionary = {}
	var total_weight := 0
	for plant_type in card_random_pool.all_card_plant_type_probability:
		var weight: int = card_random_pool.all_card_plant_type_probability[plant_type]
		var in_belt: int = card_counts.get(plant_type, 0)
		match plant_type:
			Global.PlantType.P034FlowerPot:
				var stock := clampf(float(pot_count + in_belt) / 35.0, 0.0, 1.0)
				weight = 500 if dropping_rv else int(lerpf(weight, 1.0, stock))
			Global.PlantType.P033CabbagePult, Global.PlantType.P035CornPult, Global.PlantType.P040MelonPult:
				if empty_pots <= 5:
					@warning_ignore("integer_division")
					weight /= 5 if empty_pots <= 2 else 3
		if in_belt >= 3:
			weight = 1 if in_belt >= 4 else 5
		elif plant_type == last_random_plant:
			@warning_ignore("integer_division")
			weight /= 2
		weights[plant_type] = weight
		total_weight += weight

	var draw := randi_range(1, total_weight)
	for plant_type in weights:
		draw -= weights[plant_type]
		if draw <= 0:
			return plant_type
	return pot_type

#endregion

#region 传送带开始与结束
## 开始传送带
func start_conveyor_belt():
	is_working = true
	conveyor_belt_gear.start_gear()
	if doctor_battle:
		if initial_cards_remaining > 0:
			create_new_card_timer.start(DOCTOR_INITIAL_CARD_FIRST_DELAY)
		else:
			create_new_card_timer.start(10.0)
	else:
		create_new_card_timer.start()

## 停止传送带
func stop_conveyor_belt():
	is_working = false
	conveyor_belt_gear.stop_gear()
	create_new_card_timer.stop()

## 移动卡槽（出现或隐藏）
func move_card_slot_conveyor_belt(is_appeal:bool):
	var tween = create_tween()
	if is_appeal:
		tween.tween_property(self, "position:y", 0, 0.2)

	else:
		tween.tween_property(self, "position:y", -100, 0.2)
	await tween.finished

#endregion
