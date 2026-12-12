extends Node
## 手持管理器，铲子、手套
class_name HM_Item

@onready var ui_shovel: UIShovel = %UIShovel
@onready var real_shovel: RealShovel = %RealShovel
@onready var ui_glove: UIGlove = %UIGlove
@onready var real_glove: RealGlove = %RealGlove
@onready var real_watering_can = %RealWateringCan
@onready var real_fertilizer = %RealFertilizer
@onready var real_bug_spray = %RealBugSpray
@onready var real_chlorophyll = %RealChlorophyll
@onready var ui_watering_can = %WateringCanBtn
@onready var ui_fertilizer = %FertilizerBtn
@onready var ui_bug_spray = %BugSprayBtn
@onready var ui_chlorophyll = %ChlorophyllBtn
@onready var temporary_character: Node2D = %TemporaryCharacter

## 初始化：提高鼠标光标层级，确保在天气粒子之上
## ⚠️ z_index 合法范围是 -4096 ~ 4096，写 9999 会被 Godot 判为越界并**归 0**，
##    所以这里用 4095（阳光 `Suns` 4094 之上，云影 `CloudSilhouette` 4096 之下）
##    （这几者本来就在不同画布，数值只是约定；真正让手持物压顶的是 CanvasLayerTemp 的 layer 20）
func _ready() -> void:
	temporary_character.z_index = 4095

## 手持道具状态
enum E_HmItemStatus{
	Null,
	Shovel,
	Glove,
	WateringCan,
	Fertilizer,
	BugSpray,
	Chlorophyll
}
var curr_hm_item_status := E_HmItemStatus.Null

## 正在施肥大招中的植物（防止重复施肥）
## 当前鼠标所在格子
var curr_plant_cell :PlantCell

## 当前铲子选择植物
var plant_be_shovel_look:Plant000Base
## 当前铲子所在格子植物数量
var curr_shovel_look_plant_num:int = 0

## 当前手套悬停预览的植物
var glove_look_plant:Plant000Base
## 当前手套拿起的植物
var glove_plant:Plant000Base
## 手套拿起植物所在格子
var glove_plant_cell:PlantCell
## 跟随手套显示的植物预览
var glove_carried_visual:Node2D
## 目标格子上的半透明虚影
var glove_cell_shadow:Node2D
## 当前装饰道具（肥料/杀虫剂/音乐盒）悬停预览的植物
var decor_look_plant:Plant000Base


func click_shovel():
	curr_hm_item_status = E_HmItemStatus.Shovel
	real_shovel.change_is_using(true)

func click_glove():
	curr_hm_item_status = E_HmItemStatus.Glove
	real_glove.change_is_using(true)

func click_watering_can():
	curr_hm_item_status = E_HmItemStatus.WateringCan
	if is_instance_valid(real_watering_can):
		real_watering_can.change_is_using(true)
	if is_instance_valid(ui_watering_can):
		ui_watering_can.hide_icon()

func click_fertilizer():
	curr_hm_item_status = E_HmItemStatus.Fertilizer
	if is_instance_valid(real_fertilizer):
		real_fertilizer.change_is_using(true)
	if is_instance_valid(ui_fertilizer):
		ui_fertilizer.hide_icon()

func click_bug_spray():
	curr_hm_item_status = E_HmItemStatus.BugSpray
	if is_instance_valid(real_bug_spray):
		real_bug_spray.change_is_using(true)
	if is_instance_valid(ui_bug_spray):
		ui_bug_spray.hide_icon()

func click_chlorophyll():
	curr_hm_item_status = E_HmItemStatus.Chlorophyll
	if is_instance_valid(real_chlorophyll):
		real_chlorophyll.change_is_using(true)
	if is_instance_valid(ui_chlorophyll):
		ui_chlorophyll.hide_icon()

func item_process() -> void:
	## 手套拿起植物后由 real_glove 跟随鼠标显示
	if curr_hm_item_status == E_HmItemStatus.Glove:
		return
	if curr_hm_item_status != E_HmItemStatus.Shovel:
		return
	## 铲子：高亮永远对着「鼠标所在那一层」的那一株，每帧现算。
	## 🔴 不能只靠 mouse_enter 时的缓存：铲掉一株之后缓存的数量会过时，
	## plant_be_shovel_look 还会变成"已被释放"的悬空引用，
	## 表现就是这一格再也铲不动（得把鼠标移出去再移回来才恢复）。
	var target: Plant000Base = null
	if is_instance_valid(curr_plant_cell):
		curr_shovel_look_plant_num = curr_plant_cell.get_curr_plant_num()
		if curr_shovel_look_plant_num >= 1:
			## 猫尾草要让位给南瓜；三叶草不让（铲子按鼠标层自由选，见 _resolve_cell_target）
			target = _resolve_cell_target(curr_plant_cell, curr_plant_cell.return_plant_be_shovel_look(), false)
	else:
		curr_shovel_look_plant_num = 0
	## 悬空引用先清掉：拿它去 == / != 比较会打到已释放的对象
	if not is_instance_valid(plant_be_shovel_look):
		plant_be_shovel_look = null
	if target == plant_be_shovel_look:
		return
	if plant_be_shovel_look != null:
		plant_be_shovel_look.be_shovel_look_end()
	plant_be_shovel_look = target
	if target != null:
		target.be_shovel_look()

## 鼠标进入cell
func mouse_enter(plant_cell:PlantCell):
	curr_plant_cell = plant_cell
	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 获取当前格子植物数量
			curr_shovel_look_plant_num = plant_cell.get_curr_plant_num()
			if curr_shovel_look_plant_num >= 1:
				plant_be_shovel_look = plant_cell.return_plant_be_shovel_look()
				## 铲子不让位给南瓜：三叶草要能单独铲（见 _resolve_cell_target）
				plant_be_shovel_look = _resolve_cell_target(plant_cell, plant_be_shovel_look, false)
				## 大招期间不高亮、不能铲除（三叶草可以铲，见 plant_028_blover.be_shovel_kill）
				if not is_instance_valid(plant_be_shovel_look) or plant_be_shovel_look.is_in_ultimate():
					plant_be_shovel_look = null
				else:
					plant_be_shovel_look.be_shovel_look()
		E_HmItemStatus.Glove:
			## 还没拿起植物时，悬停预览可以搬的植物
			if glove_plant == null:
				var curr_plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
				curr_plant = _resolve_cell_target(plant_cell, curr_plant)
				if is_instance_valid(curr_plant):
					## 大招期间不高亮、不能拿起；三叶草也一律不高亮（它禁止被搬走）
					if not curr_plant.is_in_ultimate() and not _is_blover_plant(curr_plant):
						glove_look_plant = curr_plant
						glove_look_plant.be_shovel_look()
			else:
				_glove_update_cell_shadow(plant_cell)
		E_HmItemStatus.Fertilizer, E_HmItemStatus.BugSpray, E_HmItemStatus.Chlorophyll:
			var _decor_plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
			if is_instance_valid(_decor_plant):
				## 大招期间不高亮、不能使用
				if not _decor_plant.is_in_ultimate():
					decor_look_plant = _decor_plant
					decor_look_plant.be_shovel_look()
func mouse_exit(plant_cell:PlantCell):
	curr_plant_cell = null

	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 如果有被铲子关注的植物
			if is_instance_valid(plant_be_shovel_look):
				plant_be_shovel_look.be_shovel_look_end()
			plant_be_shovel_look = null
			curr_shovel_look_plant_num = 0
		E_HmItemStatus.Glove:
			if glove_plant != null:
				_glove_clear_cell_shadow()
			if is_instance_valid(glove_look_plant):
				glove_look_plant.be_shovel_look_end()
				glove_look_plant = null
		E_HmItemStatus.Fertilizer, E_HmItemStatus.BugSpray, E_HmItemStatus.Chlorophyll:
			if is_instance_valid(decor_look_plant):
				decor_look_plant.be_shovel_look_end()
				decor_look_plant = null



## 判断植物是否正在施肥大招中
func _is_plant_in_ultimate(plant:Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	return plant.is_in_ultimate()

## 把「鼠标所在层取到的植物」修正成「这次操作真正该作用的那一株」。
##
## 南瓜（Shell 层）和里面的植物（Norm 层）是两个独立植物、没有父子关系，
## 正常情况下鼠标点哪一层就操作哪一层（上 1/3 Float、中 1/3 Norm、下 1/3 Shell）。
## 但猫尾草不能单独操作，必须让位给罩着它的南瓜：
##   ① 猫尾草：种下就把脚下莲叶吃掉，南瓜其实已经悬空，
##      先挪走猫尾草会让南瓜头孤零零飘在水面上 → 只能先拿南瓜（铲子/手套都一样）。
##   ② 三叶草：只有**手套**需要让位（手套拿不动三叶草，不让位的话中间层一点就等于死锁，
##      南瓜也拿不走）。**铲子不让位**（2026-11-02 22:10 用户定调）：铲子能铲三叶草，
##      此时要像其他植物一样按鼠标层自由选——指中/上部铲三叶草，指下部铲南瓜。
## [param blover_yield_to_pumpkin] 三叶草是否让位给南瓜（手套传 true，铲子传 false）
func _resolve_cell_target(plant_cell: PlantCell, plant: Plant000Base, blover_yield_to_pumpkin: bool = true) -> Plant000Base:
	if plant_cell == null or plant == null or not is_instance_valid(plant):
		return plant
	if not _is_cattail_plant(plant):
		if not (blover_yield_to_pumpkin and _is_blover_plant(plant)):
			return plant
	var shell: Plant000Base = plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]
	if is_instance_valid(shell) and shell != plant:
		return shell
	return plant

## 判断是否为猫尾草（考虑模仿者）
## 它是「被南瓜罩着时优先操作南瓜」的两种植物之一：猫尾草种下会吃掉脚下莲叶
## （condition_044_cattail.should_replace_pre_plant → 莲叶被替换、地形 17 翻回 9），
## 所以南瓜壳其实已经悬空，先把猫尾草挪走会让南瓜头孤零零飘在水面上。
## 其他植物不会吃莲叶，南瓜有立足点，不需要特判。另一种是三叶草，见 _resolve_cell_target。
func _is_cattail_plant(plant:Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if plant.plant_type == Global.PlantType.P044Cattail:
		return true
	if plant is Plant999Imitater:
		var imitater := plant as Plant999Imitater
		return imitater.imitater_plant_type == Global.PlantType.P044Cattail
	return false

## 三叶草（P028）：**只有手套搬不动**（铲子可以铲，口径 2026-11-02 21:26 改）。
## 它存在 2 秒就把自己判死，这 2 秒是 `plant_028_blover.gd::ready_norm()` 里的协程在跑，
## 里面每帧 `await get_tree().process_frame`；手套拿起＝remove_child，植物一离树
## `get_tree()` 就返回 null，协程恢复时直接崩（Invalid access ... 'process_frame' on null instance）。
## 与其在协程里到处兜底，不如从源头上让手套碰不到它。
## 铲子不同：铲是死亡消失，不用离树，所以安全（三叶草自己覆写了 be_shovel_kill 先解无敌）。
## ⚠️ 手套这条路上它**不该挡住同格子的南瓜**：_resolve_cell_target(…, true) 会先把目标
## 换成南瓜，所以判断顺序必须先解析、再调本函数。铲子侧不走这个让位（能自由选铲哪一株）。
func _is_blover_plant(plant:Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	return plant is Plant028Blover

## 点击铲掉植物
@warning_ignore("unused_parameter")
func click_cell(plant_cell:PlantCell) -> bool:
	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 引用可能已经失效（前一株刚被铲掉），is_instance_valid 先挡一道
			if not is_instance_valid(plant_be_shovel_look):
				return true
			## 大招期间不能铲除
			if plant_be_shovel_look.is_in_ultimate():
				return true
			SoundManager.play_other_SFX("plant2")
			plant_be_shovel_look.be_shovel_kill()
			## 铲掉后立刻松手：下一帧 item_process 会按格子剩余植物重建高亮
			plant_be_shovel_look = null
			return true
		E_HmItemStatus.Glove:
			if glove_plant == null:
				## 先解析出实际会拿的那一株，再判断能不能拿：
				## 猫尾草/三叶草被南瓜罩着时，目标是南瓜，不该被里面的植物挡住
				var pick_plant = _resolve_cell_target(plant_cell, plant_cell.return_plant_be_shovel_look())
				## 大招期间不能拿起
				if _is_plant_in_ultimate(pick_plant):
					return true
				## 三叶草不能拿起（原因见 _is_blover_plant 的注释）
				if _is_blover_plant(pick_plant):
					return true
				_glove_pick_up(plant_cell)
				return false
			else:
				return _glove_click_target_cell(plant_cell)
		E_HmItemStatus.WateringCan, E_HmItemStatus.Fertilizer, E_HmItemStatus.BugSpray, E_HmItemStatus.Chlorophyll:
			## 大招期间不能使用装饰道具
			var decor_plant = plant_cell.return_plant_be_shovel_look()
			if _is_plant_in_ultimate(decor_plant):
				return true
			return _decor_item_click_cell(plant_cell)
	return false
## 退出当前状态
func exit_status():
	curr_hm_item_status = E_HmItemStatus.Null
	curr_plant_cell = null
	if is_instance_valid(plant_be_shovel_look):
		plant_be_shovel_look.be_shovel_look_end()
	plant_be_shovel_look = null
	curr_shovel_look_plant_num = 0
	real_shovel.change_is_using(false)
	ui_shovel.ui_shovel_appear()

	if is_instance_valid(glove_look_plant):
		glove_look_plant.be_shovel_look_end()
	glove_look_plant = null
	if is_instance_valid(decor_look_plant):
		decor_look_plant.be_shovel_look_end()
	decor_look_plant = null

	_glove_cancel()
	real_glove.change_is_using(false)
	ui_glove.ui_glove_appear()
	if is_instance_valid(real_watering_can):
		real_watering_can.change_is_using(false)
	if is_instance_valid(real_fertilizer):
		real_fertilizer.change_is_using(false)
	if is_instance_valid(real_bug_spray):
		real_bug_spray.change_is_using(false)
	if is_instance_valid(real_chlorophyll):
		real_chlorophyll.change_is_using(false)
	if is_instance_valid(ui_watering_can):
		ui_watering_can.show_icon()
	if is_instance_valid(ui_fertilizer):
		ui_fertilizer.show_icon()
	if is_instance_valid(ui_bug_spray):
		ui_bug_spray.show_icon()
	if is_instance_valid(ui_chlorophyll):
		ui_chlorophyll.show_icon()

#region 手套搬移植物

## 拿起植物
func _glove_pick_up(plant_cell:PlantCell):
	var plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
	if plant == null or not is_instance_valid(plant):
		return

	## 里面的植物不能被单独操作时，改作用在罩着它的南瓜壳上（见 _resolve_cell_target）
	plant = _resolve_cell_target(plant_cell, plant)

	if not plant_cell.take_out_plant(plant):
		return
	## 拿起瞬间记下攻击冷却还剩多少（放在 take_out 之后：这一秒计时器还带着剩余时间）
	_glove_take_cd_snapshot(plant)
	glove_plant = plant
	glove_plant_cell = plant.plant_cell
	if is_instance_valid(glove_look_plant):
		glove_look_plant.be_shovel_look_end()
		glove_look_plant = null

	glove_carried_visual = glove_plant.body.duplicate() as Node2D
	_glove_clean_carried_visual(glove_carried_visual)
	## 入树前先清 autoplay：否则 add_child 时 AnimatedSprite2D 会从 autoplay 动画第0帧重播，
	## 手上摆件就停不到「拿起那一刻的帧」
	_glove_disable_autoplay(glove_carried_visual)
	real_glove.add_child(glove_carried_visual)
	_glove_freeze_visual(glove_carried_visual)
	## duplicate 不会复制 AnimatedSprite2D 的 frame（运行时状态），把帧号手动搬过去，
	## 让手上摆件定格在拿起时那一帧
	_glove_align_frozen_frames(glove_carried_visual)
	glove_carried_visual.z_index = -1

	## 拿起瞬间鼠标还停在同一格，不会触发 mouse_enter → 这里主动补一次原格子的虚影，
	## 否则要先移到别的格子再移回来才看得到
	## 用 glove_plant_cell 而非点击格子：玉米加农炮这类点击格子≠实际格子，虚影要落在真位置上
	if is_instance_valid(glove_plant_cell):
		_glove_update_cell_shadow(glove_plant_cell)

## 复制植物时剔除种植特效，避免复制体重新播放种植音和泥土特效
func _glove_clean_carried_visual(visual: Node2D):
	for effect: Node in visual.find_children("*", "PlantStartEffect", true, false):
		effect.free()

## 入树前清掉副本里所有 AnimatedSprite2D 的 autoplay，避免 add_child 时从第0帧重播
func _glove_disable_autoplay(visual: Node2D):
	for anim_sprite: Node in visual.find_children("*", "AnimatedSprite2D", true, false):
		(anim_sprite as AnimatedSprite2D).autoplay = ""

## 冻结搬运中的植物动画：手上的植物是 body 的副本，不冻结会在手套上继续播 idle（看起来在动）
## ⚠️ 必须在 add_child 之后调用：AnimatedSprite2D 的 autoplay 会在入树时重新起播，之前 pause 会被冲掉
func _glove_freeze_visual(visual: Node2D):
	for anim_tree: Node in visual.find_children("*", "AnimationTree", true, false):
		(anim_tree as AnimationTree).active = false
	for anim_player: Node in visual.find_children("*", "AnimationPlayer", true, false):
		(anim_player as AnimationPlayer).pause()
	for anim_sprite: Node in visual.find_children("*", "AnimatedSprite2D", true, false):
		var sp := anim_sprite as AnimatedSprite2D
		sp.autoplay = ""
		sp.pause()

## 把摆件的帧号对齐回本体拿起时那一帧。duplicate() 不复制 AnimatedSprite2D 的
## frame（运行时状态），所以得从本体逐个搬。本体的 body 与副本结构完全一致，
## find_children 遍历顺序也一致，按序一一对应即可。
func _glove_align_frozen_frames(visual: Node2D):
	if not is_instance_valid(glove_plant):
		return
	var src_sprites := glove_plant.body.find_children("*", "AnimatedSprite2D", true, false)
	var dst_sprites := visual.find_children("*", "AnimatedSprite2D", true, false)
	var n := mini(src_sprites.size(), dst_sprites.size())
	for i in n:
		var src := src_sprites[i] as AnimatedSprite2D
		var dst := dst_sprites[i] as AnimatedSprite2D
		dst.frame = src.frame

## 点击目标格子
func _glove_click_target_cell(target_cell:PlantCell) -> bool:
	if target_cell == glove_plant_cell:
		_glove_cancel()
		return true
	if _glove_can_place(target_cell):
		return _glove_place(target_cell)
	return false

## 目标格子是否可以放置
func _glove_can_place(target_cell:PlantCell) -> bool:
	if glove_plant == null or target_cell == null:
		return false
	var plant_type := _glove_get_plant_type()
	var plant_condition := _glove_get_plant_condition()
	return plant_condition.judge_is_can_plant_move(target_cell, plant_type)

## 获取被拿植物的实际类型（模仿者返回被模仿的类型）
func _glove_get_plant_type() -> Global.PlantType:
	if glove_plant == null:
		return Global.PlantType.Null
	var plant_type:Global.PlantType = glove_plant.plant_type
	if glove_plant is Plant999Imitater:
		plant_type = (glove_plant as Plant999Imitater).imitater_plant_type
	return plant_type

## 获取被拿植物的种植条件
func _glove_get_plant_condition() -> ResourcePlantCondition:
	return Global.get_plant_info(_glove_get_plant_type(), Global.PlantInfoAttribute.PlantConditionResource)

## 更新目标格子上的半透明植物虚影
func _glove_update_cell_shadow(target_cell:PlantCell):
	## 原格子始终显示虚影，其他格子按能否种植判断
	if target_cell != glove_plant_cell and not _glove_can_place(target_cell):
		_glove_clear_cell_shadow()
		return
	if not _glove_create_cell_shadow():
		return
	var plant_condition := _glove_get_plant_condition()
	glove_cell_shadow.global_position = target_cell.get_new_plant_static_shadow_global_position(plant_condition.place_plant_in_cell)

## 创建目标格子虚影，返回是否创建成功
func _glove_create_cell_shadow() -> bool:
	if is_instance_valid(glove_cell_shadow):
		return true
	if not is_instance_valid(glove_carried_visual):
		return false
	glove_cell_shadow = glove_carried_visual.duplicate() as Node2D
	temporary_character.add_child(glove_cell_shadow)
	glove_cell_shadow.position = Vector2.ZERO
	glove_cell_shadow.modulate = Color(1, 1, 1, 0.5)
	## ⚠️ 必须用绝对 z：temporary_character.z_index = 4095，相对的 z 会被抬到 4094 左右，
	##    反过来盖住手套（绝对 0）和手上那株植物（绝对 -1）。改成绝对值压到本层最低。
	glove_cell_shadow.z_as_relative = false
	glove_cell_shadow.z_index = -100
	return true

## 清除目标格子虚影
func _glove_clear_cell_shadow():
	if is_instance_valid(glove_cell_shadow):
		glove_cell_shadow.queue_free()
	glove_cell_shadow = null

## 放下植物
func _glove_place(target_cell:PlantCell) -> bool:
	if not target_cell.put_in_plant(glove_plant):
		return false
	## 接回拿起时剩下的攻击冷却（放在 clear_carried 之前：那一步会把 glove_plant 置空）
	_glove_restore_cd_snapshot(glove_plant)
	## 放下后刷新植物睡眠状态（处理昼夜切换后拿起来再放下的情况）
	if is_instance_valid(glove_plant) and glove_plant is Plant000Base:
		Global.main_game.refresh_plant_sleep(glove_plant)
	_glove_clear_carried()
	## 立即刷新所有卡片状态（玉米加农炮等紫卡的亮暗判定）
	if is_instance_valid(Global.main_game) and is_instance_valid(Global.main_game.card_manager):
		Global.main_game.card_manager.refresh_all_cards_state()
	return true

## 取消拿起，恢复植物显示
func _glove_cancel():
	if is_instance_valid(glove_plant) and is_instance_valid(glove_plant_cell):
		glove_plant_cell.put_in_plant(glove_plant, false)
		## 放回原格同样要把冷却接回去
		_glove_restore_cd_snapshot(glove_plant)
	_glove_clear_carried()

## 手套搬移：记下攻击冷却剩余量，放下时接回去
## 不这么做的话，重新入树后检测组件会误判「没敌人」把冷却清掉，植物要重新等一段随机时间
func _glove_take_cd_snapshot(plant: Plant000Base):
	if not is_instance_valid(plant):
		return
	var attack_comp := plant.get_node_or_null(^"AttackComponent") as AttackComponentBase
	if attack_comp != null:
		attack_comp.take_cd_snapshot()

func _glove_restore_cd_snapshot(plant: Plant000Base):
	if not is_instance_valid(plant):
		return
	var attack_comp := plant.get_node_or_null(^"AttackComponent") as AttackComponentBase
	if attack_comp != null:
		attack_comp.restore_cd_snapshot()

## 清空手套搬运数据
func _glove_clear_carried():
	_glove_clear_cell_shadow()
	if is_instance_valid(glove_carried_visual):
		glove_carried_visual.queue_free()
	glove_carried_visual = null
	glove_plant = null
	glove_plant_cell = null

#endregion

## 装饰道具点击格子：有植物播放动画（连续使用），无植物收回
## 点击空白处（格子缝隙/草坪外）时，尝试从高亮列表取植物执行装饰动作
func try_click_empty() -> bool:
	var plant: Plant000Base = null
	match curr_hm_item_status:
		E_HmItemStatus.WateringCan:
			plant = real_watering_can.get_first_highlighted_plant()
		E_HmItemStatus.Fertilizer:
			plant = real_fertilizer.get_first_highlighted_plant()
		E_HmItemStatus.BugSpray:
			plant = real_bug_spray.get_first_highlighted_plant()
		E_HmItemStatus.Chlorophyll:
			plant = real_chlorophyll.get_first_highlighted_plant()
	if plant == null or not is_instance_valid(plant):
		return false
	_play_decor_anim(plant)
	return true

func _decor_item_click_cell(plant_cell:PlantCell) -> bool:
	var plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
	if plant == null or not is_instance_valid(plant):
		## 当前格子没植物，从装饰道具碰撞圈的高亮列表里取第一个
		match curr_hm_item_status:
			E_HmItemStatus.WateringCan:
				plant = real_watering_can.get_first_highlighted_plant()
			E_HmItemStatus.Fertilizer:
				plant = real_fertilizer.get_first_highlighted_plant()
			E_HmItemStatus.BugSpray:
				plant = real_bug_spray.get_first_highlighted_plant()
			E_HmItemStatus.Chlorophyll:
				plant = real_chlorophyll.get_first_highlighted_plant()
	if plant == null or not is_instance_valid(plant):
		return true
	## 大招期间肥料放不上去，相当于空地自动弹回
	if curr_hm_item_status == E_HmItemStatus.Fertilizer and plant.is_in_ultimate():
		return true
	## 缠绕水草在水中且正在攻击时（同归于尽中），不能喂肥料
	if curr_hm_item_status == E_HmItemStatus.Fertilizer and plant.plant_type == Global.PlantType.P020TangleKelp:
		var kelp = plant as Plant020Tanglekelp
		if kelp != null and not kelp._is_in_water_basin() and kelp._attack_disabled_by_grap:
			return true
	_play_decor_anim(plant)
	return true

## 叶绿素逐帧动画相对「植物自身节点」的锚点偏移（实机已调准，改这个会动动画落点）
const CHLOROPHYLL_ANCHOR_OFFSET := Vector2(-35, -80)

## 在植物位置播放花园道具的使用动画（纯装饰，无增益）
func _play_decor_anim(plant:Plant000Base) -> void:
	var scene_path := ""
	match curr_hm_item_status:
		E_HmItemStatus.WateringCan: scene_path = "res://scenes/garden/01_wateringcan.tscn"
		E_HmItemStatus.Fertilizer: scene_path = "res://scenes/garden/02_fertilizer.tscn"
		E_HmItemStatus.BugSpray: scene_path = "res://scenes/garden/03_bugspray.tscn"
		E_HmItemStatus.Chlorophyll: scene_path = "res://scenes/garden/09_chlorophyll.tscn"
	if scene_path == "":
		return
	var item_scene = load(scene_path)
	if item_scene == null:
		return
	var item: Node2D = item_scene.instantiate()
	item.set_script(null)
	plant.get_parent().add_child(item)
	## 位置对齐花园原版：肥料/杀虫剂/叶绿素用植物格子+固定偏移，浇水壶在当前水壶位置原地播放
	match curr_hm_item_status:
		E_HmItemStatus.Fertilizer:
			if is_instance_valid(plant.plant_cell):
				item.global_position = plant.plant_cell.global_position + Vector2(40, 10)
		E_HmItemStatus.BugSpray:
			if is_instance_valid(plant.plant_cell):
				item.global_position = plant.plant_cell.global_position + Vector2(70, 20)
		E_HmItemStatus.Chlorophyll:
			## 逐帧动画的落点：锚点用「植物自身节点」（格高因地图而异，草坪 96 / 泳池·屋顶 83）
			if is_instance_valid(plant):
				item.global_position = plant.global_position + CHLOROPHYLL_ANCHOR_OFFSET
		E_HmItemStatus.WateringCan:
			## 多高亮时原地播放，位置取点击前水壶所在位置
			item.global_position = real_watering_can.global_position
	## 叶绿素额外挂一个常驻藤蔓环：与逐帧动画同时显示，且一直留着、不随动画消失
	if curr_hm_item_status == E_HmItemStatus.Chlorophyll:
		ChlorophyllVineRing.attach_to_plant(plant)
	## 强制置于最上层，避免被水盆等底部植物遮挡。
	## 必须是**绝对值** 4004：item 挂在「植物所在行容器」下，默认 z_as_relative=true
	## 会叠加 row*50+10（1010~1210），那样就被藤蔓环(4001)/相框(4002)盖住了。
	## 4004 = 压在藤蔓与相框之上，仍在阳光(Suns 4094)之下。
	item.z_as_relative = false
	item.z_index = 4004
	item.visible = true
	if item.has_node("Body"):
		item.get_node("Body").visible = true
	## 隐藏花园工具的金色准星圈（纯装饰动画不需要）
	if item.has_node("ZenGoldToolReticleResult"):
		item.get_node("ZenGoldToolReticleResult").visible = false
	var anim_lib: AnimationPlayer = item.get_node_or_null("AnimLib") as AnimationPlayer
	if anim_lib == null:
		item.queue_free()
		return
	match curr_hm_item_status:
		E_HmItemStatus.WateringCan:
			## 只播一次：动画不循环，0.2秒后播放浇水声(25dB)，等动画结束
			anim_lib.play("ALL_ANIMS")
			await get_tree().create_timer(0.2).timeout
			var sfx_water = SoundManager.SFXOtherMap[&"watering"]
			var player_water = SoundManager.play_sfx_with_pool(sfx_water)
			if player_water:
				player_water.volume_db = 25.0
			await anim_lib.animation_finished
			if player_water:
				player_water.stop()
		E_HmItemStatus.Fertilizer:
			## 花园原版：动画不循环，0.2秒后播放施肥声(25dB)，等动画结束
			## 大招期间禁止再次施肥
			if plant.is_in_ultimate():
				return
			## 调用植物自身的大招入口（锁、无敌、高亮、粒子、具体效果都在植物脚本里）
			if plant.has_ultimate():
				plant.start_fertilizer_ultimate()
			anim_lib.play("ALL_ANIMS")
			await get_tree().create_timer(0.2).timeout
			var sfx_fert = SoundManager.SFXOtherMap[&"fertilizer"]
			var player_fert = SoundManager.play_sfx_with_pool(sfx_fert)
			if player_fert:
				player_fert.volume_db = 25.0
			await anim_lib.animation_finished

		E_HmItemStatus.BugSpray:
			## 动画不循环，立即播放杀虫声(18dB)，等声音结束
			anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_NONE
			anim_lib.play("ALL_ANIMS")
			var sfx_bug = SoundManager.SFXOtherMap[&"bugspray"]
			var player_bug = SoundManager.play_sfx_with_pool(sfx_bug)
			if player_bug:
				player_bug.volume_db = 18.0
			await get_tree().create_timer(sfx_bug.get_length()).timeout
		E_HmItemStatus.Chlorophyll:
			## 叶绿素：纯装饰，播放一次逐帧动画，无音效
			anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_NONE
			anim_lib.play("ALL_ANIMS")
			await anim_lib.animation_finished
	item.queue_free()
