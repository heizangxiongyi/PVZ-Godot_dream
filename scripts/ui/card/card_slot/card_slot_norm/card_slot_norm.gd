extends Control
## 正常卡槽
class_name CardSlotNorm

## 临时卡片存放节点，避免卡片被挡住
@onready var temporary_card: Control = $TemporaryCard
## 待选卡槽
@onready var card_slot_candidate: CardSlotCandidate = $CardSlotCandidate
## 出战卡槽节点
@onready var card_slot_battle: CardSlotBattle = $CardSlotBattle
## 开始游戏按钮（选卡界面右下角）
@onready var start_game_button: TextureButton = $CardSlotCandidate/TextureButton

## 关卡数据引用
var game_para: ResourceLevelData

## 蘑菇类植物（白天需咖啡豆唤醒）
const MUSHROOM_TYPES:Array[Global.PlantType] = [
	Global.PlantType.P009PuffShroom,
	Global.PlantType.P010SunShroom,
	Global.PlantType.P011FumeShroom,
	Global.PlantType.P013HypnoShroom,
	Global.PlantType.P014ScaredyShroom,
	Global.PlantType.P015IceShroom,
	Global.PlantType.P016DoomShroom,
	Global.PlantType.P025SeaShroom,
	Global.PlantType.P032MagnetShroom,
	Global.PlantType.P043GloomShroom,
]
## 需要水盆才能种的水生植物
const WATER_BASIN_REQUIRED_TYPES:Array[Global.PlantType] = [
	Global.PlantType.P020TangleKelp,
	Global.PlantType.P025SeaShroom,
	Global.PlantType.P044Cattail,
]


## 初始化出战卡槽，管理器调用
func init_card_slot_norm(game_para:ResourceLevelData):
	self.game_para = game_para
	## 调试：夜晚/迷雾/屋顶关卡开局阳光改为 5000，方便测试
	var start_sun := game_para.start_sun
	if not game_para.is_day or game_para.game_sences == Global.MainScenes.MainGameRoof:
		start_sun = 5000
	card_slot_battle.init_card_slot_battle(game_para.max_choosed_card_num, start_sun)

	for i in card_slot_candidate.all_card_candidate_containers_plant:
		var card:Card = card_slot_candidate.all_card_candidate_containers_plant[i].card
		card.signal_card_click.connect(_on_card_click.bind(card))
	for i in card_slot_candidate.all_card_candidate_containers_zombie:
		var card:Card = card_slot_candidate.all_card_candidate_containers_zombie[i].card
		card.signal_card_click.connect(_on_card_click.bind(card))
	for i in card_slot_candidate.all_card_candidate_containers_plant_imitater:
		var card:Card = card_slot_candidate.all_card_candidate_containers_plant_imitater[i].card
		card.signal_card_click.connect(_on_imitater_card_click.bind(card))

	## 初始化预选卡
	if game_para.pre_choosed_card_list_plant or game_para.pre_choosed_card_list_zombie:
		init_pre_choosed_card(game_para.pre_choosed_card_list_plant, game_para.pre_choosed_card_list_zombie)
	## 初始化选卡灰化状态
	_refresh_candidate_card_state()

# 重选上次卡片
func _on_re_card_button_pressed() -> void:
	Global.load_selected_cards()
	_restore_selected_cards(Global.selected_cards)


func _restore_selected_cards(saved_cards: Array) -> void:
	# 旧存档中的卡可能已移除，当前关卡也可能没有对应的候选卡。
	for entry in saved_cards:
		if not entry is Dictionary:
			continue
		var container: CardCandidateContainer
		var imitate := false
		if entry.has("plant_type"):
			var plant_id: int = AllCards.plant_card_ids.get(int(entry["plant_type"]), -1)
			if plant_id < 0:
				continue
			imitate = entry.get("is_imitater", false)
			if imitate:
				var imitater := card_slot_candidate.card_imitater
				if not is_instance_valid(imitater) or imitater.is_be_choosed_imitater:
					continue
				container = card_slot_candidate.all_card_candidate_containers_plant_imitater.get(plant_id)
			else:
				container = card_slot_candidate.all_card_candidate_containers_plant.get(plant_id)
		elif entry.has("zombie_type"):
			var zombie_id: int = AllCards.zombie_card_ids.get(int(entry["zombie_type"]), -1)
			if zombie_id < 0:
				continue
			container = card_slot_candidate.all_card_candidate_containers_zombie.get(zombie_id)
		else:
			continue
		if not is_instance_valid(container) or not is_instance_valid(container.card):
			continue
		if imitate or not container.card.is_choosed_pre_card:
			container.card._on_button_pressed()


## 取消所有已选卡片
func _on_cancal_card_button_pressed() -> void:
	for i in range(card_slot_battle.curr_cards.size()-1, -1, -1):
		card_slot_battle.curr_cards[i]._on_button_pressed()

## 开始游戏按钮
func _on_texture_button_pressed() -> void:
	## 🔴 点完立刻交还键盘焦点。待选卡槽只是被平移到屏幕外（y 89→615），节点还活着、
	## 焦点也还在这个按钮上，玩家接着按 Enter（ui_accept）会反复触发 pressed，
	## 把整条开场流程重跑一遍 → 「好 / 准备 / 开始」红字一遍遍重播。
	start_game_button.release_focus()
	## 卡槽正常选卡结束开始游戏
	EventBus.push_event("card_slot_norm_start_game")
	#card_disconnect_click_in_choose()
	## 保存上次选卡
	Global.selected_cards.clear()
	for card:Card in card_slot_battle.curr_cards:
		var card_type_data:={}
		if card.card_plant_type != Global.PlantType.Null:
			card_type_data["plant_type"] = card.card_plant_type
			if card.is_imitater:
				card_type_data["is_imitater"] = true
		elif card.card_zombie_type != Global.ZombieType.Null:
			card_type_data["zombie_type"] = card.card_zombie_type
		else:
			print("error:当前卡牌类型不为植物也不为僵尸")
		Global.selected_cards.append(card_type_data)

	Global.save_selected_cards()

## 初始化系统预选卡
## 从AllCards中复制一张新卡,隐藏card_slot_candidate的卡片
func init_pre_choosed_card(card_type_list:Array[Global.PlantType], card_type_list_zombie:Array[Global.ZombieType]):
	for i in card_type_list.size():
		var card:Card
		var plant_type:Global.PlantType = card_type_list[i]
		var zombie_type:Global.ZombieType = card_type_list_zombie[i]
		var character_type:Global.CharacterType = GlobalUtils.get_character_type(plant_type, zombie_type)
		match character_type:
			Global.CharacterType.Plant:
				card_slot_candidate.all_card_candidate_containers_plant[AllCards.plant_card_ids[plant_type]].card.visible = false
				card_slot_candidate.all_card_candidate_containers_plant[AllCards.plant_card_ids[plant_type]].card.is_choosed_pre_card = true
				card = AllCards.all_plant_card_prefabs[plant_type].duplicate()
			Global.CharacterType.Zombie:
				card_slot_candidate.all_card_candidate_containers_zombie[AllCards.zombie_card_ids[zombie_type]].card.visible = false
				card_slot_candidate.all_card_candidate_containers_zombie[AllCards.zombie_card_ids[zombie_type]].card.is_choosed_pre_card = true
				card = AllCards.all_zombie_card_prefabs[zombie_type].duplicate()
			Global.CharacterType.Null:
				continue

		card_slot_battle.curr_cards.append(card)
		pre_choosed_card(card, card_slot_battle.cards_placeholder[len(card_slot_battle.curr_cards)-1])
	## 预选卡断开鼠标点击信号
	card_disconnect_click_in_choose()

## 游戏选卡阶段时，卡片被点击
func _on_card_click(card:Card):
	## 非选卡阶段直接返回
	if Global.main_game.main_game_progress != MainGameManager.E_MainGameProgress.CHOOSE_CARD\
		and Global.main_game.main_game_progress != MainGameManager.E_MainGameProgress.RE_CHOOSE_CARD:
		return
	## 被灰化禁用的卡片不可选（buzzer音量放大2倍）
	if card.has_meta("choosing_disabled"):
		var _sfx_buzzer = SoundManager.SFXOtherMap[&"buzzer"]
		var _player_buzzer = SoundManager.play_sfx_with_pool(_sfx_buzzer)
		if _player_buzzer:
			_player_buzzer.volume_db = 6.0
		return
	SoundManager.play_other_SFX("tap")
	# 如果card被选择，取消选取，后面的card向前移动
	if card.is_choosed_pre_card:
		var removed_type: Global.PlantType = card.card_plant_type
		card.is_choosed_pre_card = false
		var card_idx = card_slot_battle.curr_cards.find(card)
		card_slot_battle.curr_cards.erase(card)
		for i in range(card_idx, card_slot_battle.curr_cards.size()):
			move_card_to(card_slot_battle.curr_cards[i], card_slot_battle.cards_placeholder[i])
		move_card_to(card, card.card_candidate_container)
		## 退选前置卡牌后，自动退选依赖它的卡牌（咖啡豆→蘑菇，水盆→水生植物）
		await _auto_remove_dependent_cards(removed_type)
		_refresh_candidate_card_state()

	## 如果没被选取，放在最后一位
	else:
		if card_slot_battle.curr_cards.size() >= card_slot_battle.cards_placeholder.size():
			SoundManager.play_other_SFX("buzzer")
			return
		else:
			card.is_choosed_pre_card = true
			card_slot_battle.curr_cards.append(card)
			move_card_to(card, card_slot_battle.cards_placeholder[card_slot_battle.curr_cards.size()-1])
			_refresh_candidate_card_state()

## 游戏选卡阶段时，模仿者卡片被点击
func _on_imitater_card_click(card:Card):
	## 非选卡阶段直接返回
	if Global.main_game.main_game_progress != MainGameManager.E_MainGameProgress.CHOOSE_CARD\
		and Global.main_game.main_game_progress != MainGameManager.E_MainGameProgress.RE_CHOOSE_CARD:
		return
	## 被灰化禁用的模仿者卡片不可选
	if card.has_meta("choosing_disabled"):
		var _sfx_buzzer = SoundManager.SFXOtherMap[&"buzzer"]
		var _player_buzzer = SoundManager.play_sfx_with_pool(_sfx_buzzer)
		if _player_buzzer:
			_player_buzzer.volume_db = 6.0
		return
	SoundManager.play_other_SFX("tap")
	# 如果card被选择，取消选取，后面的card向前移动
	if card.is_choosed_pre_card:
		var removed_type: Global.PlantType = card.card_plant_type
		card.is_choosed_pre_card = false
		var card_idx = card_slot_battle.curr_cards.find(card)
		card_slot_battle.curr_cards.erase(card)
		for i in range(card_idx, card_slot_battle.curr_cards.size()):
			move_card_to(card_slot_battle.curr_cards[i], card_slot_battle.cards_placeholder[i])
		## 先立即退选依赖卡牌（蘑菇/水生植物），不等模仿者自身的移动动画
		await _auto_remove_dependent_cards(removed_type)
		await move_card_to(card, card_slot_candidate.card_imitater)
		card.reparent(card.card_candidate_container, false)
		card_slot_candidate.imitater_be_choosed_cancel()
		_refresh_candidate_card_state()

	## 如果没被选取，放在最后一位
	else:
		if card_slot_battle.curr_cards.size() >= card_slot_battle.cards_placeholder.size():
			SoundManager.play_other_SFX("buzzer")
			card_slot_candidate.imitater_card_slot_disappear()
			return
		else:
			card.is_choosed_pre_card = true
			card_slot_battle.curr_cards.append(card)
			card.reparent(card_slot_candidate.card_imitater, false)
			move_card_to(card, card_slot_battle.cards_placeholder[card_slot_battle.curr_cards.size()-1])
			card_slot_candidate.imitater_be_choosed()
			_refresh_candidate_card_state()


## 移动card到目标点位置
func move_card_to(card:Card, target_parent):
	card.button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.reparent(temporary_card)

	var tween = create_tween()
	tween.tween_property(card, "global_position", target_parent.global_position, 0.2) # 时间可以改短点

	await tween.finished
	card.reparent(target_parent)

	card.button.mouse_filter = Control.MOUSE_FILTER_PASS

## 选卡结束后，卡片断开连接，游戏开始后修改点击信号连接
func card_disconnect_click_in_choose():
	for card in card_slot_battle.curr_cards:
		if card.signal_card_click.is_connected(_on_card_click.bind(card)):
			card.signal_card_click.disconnect(_on_card_click.bind(card))

## 系统预选卡
func pre_choosed_card(card:Card, target_parent):
	target_parent.add_child(card)
	card.position = Vector2.ZERO
	#card.card_change_cool_time(0)

	## 罐子模式下系统预选卡无冷却
	if Global.main_game.game_para.is_pot_mode:
		if card.card_plant_type != Global.PlantType.Null:
			if Global.zero_cd_plnat_card_type_on_pot_mode.has(card.card_plant_type):
				card.card_change_cool_time(0)
		## 僵尸卡牌都无冷却
		elif card.card_zombie_type != Global.ZombieType.Null:
			card.card_change_cool_time(0)

### 预选卡隐藏对应待选卡槽的卡片(植物)
#func disappear_card_slot_candidate_plant(plant_type):
	#card_slot_candidate.all_card_candidate_containers_plant[AllCards.plant_card_ids[plant_type]].card.visible = false
	#
### 预选卡隐藏对应待选卡槽的卡片(僵尸)
#func disappear_card_slot_candidate_zombie(zombie_type):
	#card_slot_candidate.all_card_candidate_containers_zombie[AllCards.zombie_card_ids[zombie_type]].card.visible = false

## 移动卡槽（出现或隐藏）
func move_card_slot_candidate(is_appeal:bool):
	var tween = create_tween()
	if is_appeal:
		tween.tween_property(card_slot_candidate, "position",Vector2(0, 89.0), 0.2) # 时间可以改短点
	else:
		tween.tween_property(card_slot_candidate, "position",Vector2(0, 615.0), 0.2) # 时间可以改短点

	await tween.finished

## 判断某植物是否已被选中
func _is_plant_choosed(plant_type:Global.PlantType) -> bool:
	for card in card_slot_battle.curr_cards:
		if card.card_plant_type == plant_type:
			return true
	return false

## 判断当前关卡是否有水（泳池/迷雾）
func _level_has_water() -> bool:
	return game_para.game_BG == ResourceLevelData.GameBg.Pool \
		or game_para.game_BG == ResourceLevelData.GameBg.Fog

## 退选前置卡牌后，自动退选依赖它的卡牌（咖啡豆→蘑菇，水盆→水生植物）
## 注意：如果卡槽里还有同类型卡牌（包括模仿者版本），则不退选依赖卡牌
func _auto_remove_dependent_cards(removed_type: Global.PlantType):
	var dependent_types: Array[Global.PlantType] = []
	## 咖啡豆退选后，检查是否还有咖啡豆（正常或模仿者），没有才退选白天关卡的蘑菇
	if removed_type == Global.PlantType.P036CoffeeBean and game_para.is_day:
		if not _is_plant_choosed(Global.PlantType.P036CoffeeBean):
			dependent_types = MUSHROOM_TYPES.duplicate()
	## 水盆退选后，检查是否还有水盆（正常或模仿者），没有才退选无水关卡的水生植物
	elif removed_type == Global.PlantType.P063WaterBasin and not _level_has_water():
		if not _is_plant_choosed(Global.PlantType.P063WaterBasin):
			dependent_types = WATER_BASIN_REQUIRED_TYPES.duplicate()

	if dependent_types.is_empty():
		return

	## 收集需要退选的卡牌
	var to_remove: Array[Card] = []
	for c in card_slot_battle.curr_cards:
		if dependent_types.has(c.card_plant_type):
			to_remove.append(c)

	## 逐个退选（直接操作，不触发点击信号避免递归）
	for c in to_remove:
		c.is_choosed_pre_card = false
		var idx = card_slot_battle.curr_cards.find(c)
		card_slot_battle.curr_cards.erase(c)
		for i in range(idx, card_slot_battle.curr_cards.size()):
			move_card_to(card_slot_battle.curr_cards[i], card_slot_battle.cards_placeholder[i])
		if c.is_imitater:
			## 模仿者卡牌需要特殊处理：移回模仿者槽位→reparent→取消选中状态
			await move_card_to(c, card_slot_candidate.card_imitater)
			c.reparent(c.card_candidate_container, false)
			card_slot_candidate.imitater_be_choosed_cancel()
		else:
			move_card_to(c, c.card_candidate_container)

## 刷新所有候选卡片的灰化状态
func _refresh_candidate_card_state():
	var has_coffee: bool = _is_plant_choosed(Global.PlantType.P036CoffeeBean)
	var has_water_basin: bool = _is_plant_choosed(Global.PlantType.P063WaterBasin)
	var level_has_water: bool = _level_has_water()

	for card_id in card_slot_candidate.all_card_candidate_containers_plant:
		var container: CardCandidateContainer = card_slot_candidate.all_card_candidate_containers_plant[card_id]
		var card: Card = container.card
		## 已选中的卡片不灰化
		if card.is_choosed_pre_card:
			card.modulate = Color.WHITE
			card.remove_meta("choosing_disabled")
			continue
		var plant_type: Global.PlantType = card.card_plant_type
		var disabled := false
		## 规则1：白天关卡未选咖啡豆 → 蘑菇灰化
		if game_para.is_day and not has_coffee and MUSHROOM_TYPES.has(plant_type):
			disabled = true
		## 规则2：无水关卡 → 荷叶灰化
		if not level_has_water and plant_type == Global.PlantType.P017LilyPad:
			disabled = true
		## 规则3：无水关卡且未选水盆 → 水生植物灰化（有水关卡可直接种水里，不需水盆）
		if not level_has_water and not has_water_basin and WATER_BASIN_REQUIRED_TYPES.has(plant_type):
			disabled = true

		if disabled:
			card.modulate = Color(0.4, 0.4, 0.4)
			card.set_meta("choosing_disabled", true)
		else:
			card.modulate = Color.WHITE
			card.remove_meta("choosing_disabled")

	## 模仿者候选卡同样遵守选卡灰化逻辑
	for card_id in card_slot_candidate.all_card_candidate_containers_plant_imitater:
		var container_im: CardCandidateContainer = card_slot_candidate.all_card_candidate_containers_plant_imitater[card_id]
		var card_im: Card = container_im.card
		if card_im.is_choosed_pre_card:
			card_im.modulate = Color.WHITE
			card_im.remove_meta("choosing_disabled")
			continue
		var plant_type_im: Global.PlantType = card_im.card_plant_type
		var disabled_im := false
		if game_para.is_day and not has_coffee and MUSHROOM_TYPES.has(plant_type_im):
			disabled_im = true
		if not level_has_water and plant_type_im == Global.PlantType.P017LilyPad:
			disabled_im = true
		if not level_has_water and not has_water_basin and WATER_BASIN_REQUIRED_TYPES.has(plant_type_im):
			disabled_im = true
		if disabled_im:
			card_im.modulate = Color(0.4, 0.4, 0.4)
			card_im.set_meta("choosing_disabled", true)
		else:
			card_im.modulate = Color.WHITE
			card_im.remove_meta("choosing_disabled")

## 移动待选卡槽（出现或隐藏）
func move_card_slot_battle(is_appeal:bool, appeal_time:= 0.2):
	var tween = create_tween()
	if is_appeal:
		tween.tween_property(card_slot_battle, "position",Vector2(0, 0), appeal_time)
	else:
		tween.tween_property(card_slot_battle, "position",Vector2(0, -100.0), appeal_time)
	await tween.finished
