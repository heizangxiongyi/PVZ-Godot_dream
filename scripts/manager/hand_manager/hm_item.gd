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
@onready var real_phonograph = %RealPhonograph
@onready var ui_watering_can = %WateringCanBtn
@onready var ui_fertilizer = %FertilizerBtn
@onready var ui_bug_spray = %BugSprayBtn
@onready var ui_phonograph = %PhonographBtn
@onready var temporary_character: Node2D = %TemporaryCharacter

## 手持道具状态
enum E_HmItemStatus{
	Null,
	Shovel,
	Glove,
	WateringCan,
	Fertilizer,
	BugSpray,
	Phonograph
}
var curr_hm_item_status := E_HmItemStatus.Null

## 正在施肥大招中的植物（防止重复施肥）
var _ultimate_plants := {}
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

func click_phonograph():
	curr_hm_item_status = E_HmItemStatus.Phonograph
	if is_instance_valid(real_phonograph):
		real_phonograph.change_is_using(true)
	if is_instance_valid(ui_phonograph):
		ui_phonograph.hide_icon()

func item_process() -> void:
	## 手套拿起植物后由 real_glove 跟随鼠标显示
	if curr_hm_item_status == E_HmItemStatus.Glove:
		return
	## 如果有预铲植物并且当前格子有多个植物时
	if plant_be_shovel_look and curr_shovel_look_plant_num >= 2:
		var new_plant_be_shovel_look = curr_plant_cell.return_plant_be_shovel_look()
		## 猫尾草特判：被南瓜罩着时，铲子预览只能显示南瓜
		if _is_cattail_plant(new_plant_be_shovel_look) and is_instance_valid(curr_plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]):
			new_plant_be_shovel_look = curr_plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]
		if new_plant_be_shovel_look == plant_be_shovel_look:
			pass
		else:
			plant_be_shovel_look.be_shovel_look_end()
			plant_be_shovel_look = new_plant_be_shovel_look
			plant_be_shovel_look.be_shovel_look()

## 鼠标进入cell
func mouse_enter(plant_cell:PlantCell):
	curr_plant_cell = plant_cell
	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 获取当前格子植物数量
			curr_shovel_look_plant_num = plant_cell.get_curr_plant_num()
			if curr_shovel_look_plant_num >= 1:
				plant_be_shovel_look = plant_cell.return_plant_be_shovel_look()
				## 猫尾草特判：被南瓜罩着时，只能先看到南瓜
				if _is_cattail_plant(plant_be_shovel_look) and is_instance_valid(plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]):
					plant_be_shovel_look = plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]
				## 大招期间不高亮、不能铲除
				if _ultimate_plants.has(plant_be_shovel_look):
					plant_be_shovel_look = null
				else:
					plant_be_shovel_look.be_shovel_look()
		E_HmItemStatus.Glove:
			## 还没拿起植物时，悬停预览可以搬的植物
			if glove_plant == null:
				var curr_plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
				if is_instance_valid(curr_plant):
					## 猫尾草特判：被南瓜罩着时，悬停预览只能显示南瓜
					if _is_cattail_plant(curr_plant) and is_instance_valid(plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]):
						curr_plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]
					## 大招期间不高亮、不能拿起
					if not _ultimate_plants.has(curr_plant):
						glove_look_plant = curr_plant
						glove_look_plant.be_shovel_look()
			else:
				_glove_update_cell_shadow(plant_cell)
		E_HmItemStatus.Fertilizer, E_HmItemStatus.BugSpray, E_HmItemStatus.Phonograph:
			var _decor_plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
			if is_instance_valid(_decor_plant):
				## 大招期间不高亮、不能使用
				if not _ultimate_plants.has(_decor_plant):
					decor_look_plant = _decor_plant
					decor_look_plant.be_shovel_look()
func mouse_exit(plant_cell:PlantCell):
	curr_plant_cell = null

	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 如果有被铲子关注的植物
			if plant_be_shovel_look:
				plant_be_shovel_look.be_shovel_look_end()
				plant_be_shovel_look = null
				curr_shovel_look_plant_num = 0
		E_HmItemStatus.Glove:
			if glove_plant != null:
				_glove_clear_cell_shadow()
			if is_instance_valid(glove_look_plant):
				glove_look_plant.be_shovel_look_end()
				glove_look_plant = null
		E_HmItemStatus.Fertilizer, E_HmItemStatus.BugSpray, E_HmItemStatus.Phonograph:
			if is_instance_valid(decor_look_plant):
				decor_look_plant.be_shovel_look_end()
				decor_look_plant = null



## 判断植物是否正在施肥大招中
func _is_plant_in_ultimate(plant:Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	return _ultimate_plants.has(plant)

## 点击铲掉植物
@warning_ignore("unused_parameter")
func click_cell(plant_cell:PlantCell) -> bool:
	match curr_hm_item_status:
		E_HmItemStatus.Shovel:
			## 大招期间不能铲除
			if plant_be_shovel_look and _ultimate_plants.has(plant_be_shovel_look):
				return true
			if plant_be_shovel_look:
				SoundManager.play_other_SFX("plant2")
				plant_be_shovel_look.be_shovel_kill()
				return true
			return true
		E_HmItemStatus.Glove:
			if glove_plant == null:
				## 大招期间不能拿起
				var pick_plant = plant_cell.return_plant_be_shovel_look()
				if _is_plant_in_ultimate(pick_plant):
					return true
				_glove_pick_up(plant_cell)
				return false
			else:
				return _glove_click_target_cell(plant_cell)
		E_HmItemStatus.WateringCan, E_HmItemStatus.Fertilizer, E_HmItemStatus.BugSpray, E_HmItemStatus.Phonograph:
			## 大招期间不能使用装饰道具
			var decor_plant = plant_cell.return_plant_be_shovel_look()
			if _is_plant_in_ultimate(decor_plant):
				return true
			return _decor_item_click_cell(plant_cell)
	return false
## 退出当前状态
func exit_status():
	curr_hm_item_status = E_HmItemStatus.Null
	if plant_be_shovel_look:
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
	if is_instance_valid(real_phonograph):
		real_phonograph.change_is_using(false)
	if is_instance_valid(ui_watering_can):
		ui_watering_can.show_icon()
	if is_instance_valid(ui_fertilizer):
		ui_fertilizer.show_icon()
	if is_instance_valid(ui_bug_spray):
		ui_bug_spray.show_icon()
	if is_instance_valid(ui_phonograph):
		ui_phonograph.show_icon()

#region 手套搬移植物

## 拿起植物
func _glove_pick_up(plant_cell:PlantCell):
	var plant: Plant000Base = plant_cell.return_plant_be_shovel_look()
	if plant == null or not is_instance_valid(plant):
		return

	## 猫尾草特判：被南瓜罩着时，只能先拿起南瓜
	if _is_cattail_plant(plant) and is_instance_valid(plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]):
		plant = plant_cell.plant_in_cell[Global.PlacePlantInCell.Shell]

	if not plant_cell.take_out_plant(plant):
		return
	glove_plant = plant
	glove_plant_cell = plant.plant_cell
	if is_instance_valid(glove_look_plant):
		glove_look_plant.be_shovel_look_end()
		glove_look_plant = null

	glove_carried_visual = glove_plant.body.duplicate() as Node2D
	_glove_clean_carried_visual(glove_carried_visual)
	real_glove.add_child(glove_carried_visual)
	glove_carried_visual.z_index = -1

## 复制植物时剔除种植特效，避免复制体重新播放种植音和泥土特效
func _glove_clean_carried_visual(visual: Node2D):
	for effect: Node in visual.find_children("*", "PlantStartEffect", true, false):
		effect.free()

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

## 判断是否为猫尾草（考虑模仿者）
func _is_cattail_plant(plant:Plant000Base) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if plant.plant_type == Global.PlantType.P044Cattail:
		return true
	if plant is Plant999Imitater:
		var imitater := plant as Plant999Imitater
		return imitater.imitater_plant_type == Global.PlantType.P044Cattail
	return false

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
	_glove_clear_carried()
	return true

## 取消拿起，恢复植物显示
func _glove_cancel():
	if is_instance_valid(glove_plant) and is_instance_valid(glove_plant_cell):
		glove_plant_cell.put_in_plant(glove_plant, false)
	_glove_clear_carried()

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
		E_HmItemStatus.Phonograph:
			plant = real_phonograph.get_first_highlighted_plant()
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
			E_HmItemStatus.Phonograph:
				plant = real_phonograph.get_first_highlighted_plant()
	if plant == null or not is_instance_valid(plant):
		return true
	## 大招期间肥料放不上去，相当于空地自动弹回
	if curr_hm_item_status == E_HmItemStatus.Fertilizer and _ultimate_plants.has(plant):
		return true
	## 缠绕水草在水中且正在攻击时（同归于尽中），不能喂肥料
	if curr_hm_item_status == E_HmItemStatus.Fertilizer and plant.plant_type == Global.PlantType.P020TangleKelp:
		var kelp = plant as Plant020Tanglekelp
		if kelp != null and not kelp._is_in_water_basin() and kelp._attack_disabled_by_grap:
			return true
	_play_decor_anim(plant)
	return true

## 在植物位置播放花园道具的使用动画（纯装饰，无增益）
func _play_decor_anim(plant:Plant000Base) -> void:
	var scene_path := ""
	match curr_hm_item_status:
		E_HmItemStatus.WateringCan: scene_path = "res://scenes/garden/01_wateringcan.tscn"
		E_HmItemStatus.Fertilizer: scene_path = "res://scenes/garden/02_fertilizer.tscn"
		E_HmItemStatus.BugSpray: scene_path = "res://scenes/garden/03_bugspray.tscn"
		E_HmItemStatus.Phonograph: scene_path = "res://scenes/garden/04_phonograph.tscn"
	if scene_path == "":
		return
	var item_scene = load(scene_path)
	if item_scene == null:
		return
	var item: Node2D = item_scene.instantiate()
	item.set_script(null)
	plant.get_parent().add_child(item)
	## 位置对齐花园原版：肥料/杀虫剂/音乐盒用植物格子+固定偏移，浇水壶在当前水壶位置原地播放
	match curr_hm_item_status:
		E_HmItemStatus.Fertilizer:
			if is_instance_valid(plant.plant_cell):
				item.global_position = plant.plant_cell.global_position + Vector2(40, 10)
		E_HmItemStatus.BugSpray:
			if is_instance_valid(plant.plant_cell):
				item.global_position = plant.plant_cell.global_position + Vector2(70, 20)
		E_HmItemStatus.Phonograph:
			if is_instance_valid(plant.plant_cell):
				item.global_position = plant.plant_cell.global_position + Vector2(66, 70)
		E_HmItemStatus.WateringCan:
			## 多高亮时原地播放，位置取点击前水壶所在位置
			item.global_position = real_watering_can.global_position
	## 强制置于最上层，避免被水盆等底部植物遮挡
	item.z_index = 1000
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
			## 花园原版：动画不循环，0.2秒后播放施肥声(12dB)，等动画结束

			## 肥料放上去的那一刻立即触发粒子
			## 大招期间禁止再次施肥
			if _ultimate_plants.has(plant):
				return
			_ultimate_plants[plant] = true
			anim_lib.play("ALL_ANIMS")
			var particles = _spawn_fertilizer_particles(plant)
			## 肥料按下去那一刻同时进入高能高亮
			_apply_high_energy(plant)
			## 肥料大招：连续发射30颗豆子
			match plant.plant_type:
				Global.PlantType.P001PeaShooterSingle: _fertilizer_ultimate(plant, particles)
				Global.PlantType.P002SunFlower: _fertilizer_ultimate_sunflower(plant, particles)
				Global.PlantType.P020TangleKelp: _fertilizer_ultimate_tangle_kelp(plant, particles)
			await get_tree().create_timer(0.2).timeout
			var sfx_fert = SoundManager.SFXOtherMap[&"fertilizer"]
			var player_fert = SoundManager.play_sfx_with_pool(sfx_fert)
			if player_fert:
				player_fert.volume_db = 25.0
			## 用独立定时器在动画结束后触发粒子，避免async被exit_status中断
			await anim_lib.animation_finished
		E_HmItemStatus.BugSpray:
			## 花园原版：动画循环，立即播放杀虫声(18dB)，等声音结束
			anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_LINEAR
			anim_lib.play("ALL_ANIMS")
			var sfx_bug = SoundManager.SFXOtherMap[&"bugspray"]
			var player_bug = SoundManager.play_sfx_with_pool(sfx_bug)
			if player_bug:
				player_bug.volume_db = 18.0
			await get_tree().create_timer(sfx_bug.get_length()).timeout
		E_HmItemStatus.Phonograph:
			## 动画循环，播放音乐盒声(6dB)，与BGM叠加，等声音结束
			anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_LINEAR
			anim_lib.play("ALL_ANIMS")
			var sfx_phono = SoundManager.SFXOtherMap[&"phonograph"]
			var player_phono = SoundManager.play_sfx_with_pool(sfx_phono)
			if player_phono:
				player_phono.volume_db = 18.0
			await get_tree().create_timer(sfx_phono.get_length()).timeout
	item.queue_free()

## 施肥后创建粒子（仅豌豆射手），返回引用由大招结束时清理
func _spawn_fertilizer_particles(plant:Plant000Base) -> GPUParticles2D:
	if not is_instance_valid(plant):
		return null
	if plant.plant_type != Global.PlantType.P001PeaShooterSingle and plant.plant_type != Global.PlantType.P002SunFlower and plant.plant_type != Global.PlantType.P020TangleKelp:
		return null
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
	plant.get_parent().add_child(particles)
	var particle_y_offset := -35.0
	if plant.plant_type == Global.PlantType.P020TangleKelp:
		particle_y_offset = -25.0
	particles.global_position = plant.global_position + Vector2(0, particle_y_offset)
	particles.emitting = true
	return particles

## 施肥后进入高能高亮（仅豌豆射手，原色×1.5），由大招结束时恢复
func _apply_high_energy(plant) -> void:
	if not is_instance_valid(plant):
		return
	if plant.plant_type != Global.PlantType.P001PeaShooterSingle and plant.plant_type != Global.PlantType.P002SunFlower and plant.plant_type != Global.PlantType.P020TangleKelp:
		return
	plant.modulate = Color(1.5, 1.5, 1.5, 1)
	plant.is_ultimate_invincible = true

## 恢复原色
func _restore_high_energy(plant) -> void:
	if is_instance_valid(plant):
		plant.modulate = Color(1, 1, 1, 1)
		plant.is_ultimate_invincible = false

## 肥料大招：20倍速30次攻击，结束后统一清理粒子和高亮
func _fertilizer_ultimate(plant:Plant000Base, particles:GPUParticles2D) -> void:
	if not is_instance_valid(plant):
		return
	if plant.plant_type != Global.PlantType.P001PeaShooterSingle:
		return
	var attack_comp = plant.get_node_or_null("AttackComponent")
	if attack_comp == null:
		return
	var anim_tree = attack_comp.animation_tree
	var original_speed := 1.0
	if anim_tree != null:
		original_speed = anim_tree.get("parameters/TimeScale/scale")
		anim_tree.set("parameters/TimeScale/scale", original_speed * 20.0)
	for i in range(30):
		if not is_instance_valid(plant) or not is_instance_valid(attack_comp):
			if is_instance_valid(particles): particles.queue_free()
			_restore_high_energy(plant)
			return
		if anim_tree != null:
			anim_tree.set(attack_comp.attack_para, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		await get_tree().create_timer(attack_comp.attack_cd / 20.0).timeout
	_ultimate_plants.erase(plant)
	## 大招结束：恢复原速、停止粒子、恢复高亮
	if anim_tree != null and is_instance_valid(plant):
		anim_tree.set("parameters/TimeScale/scale", original_speed)
	if is_instance_valid(particles):
		particles.emitting = false
		particles.queue_free()
	_restore_high_energy(plant)

## 向日葵施肥大招：产出一枚二倍大、面额300的阳光，动画结束后清理粒子和高亮
func _fertilizer_ultimate_sunflower(plant:Plant000Base, particles:GPUParticles2D) -> void:
	if not is_instance_valid(plant):
		return
	var create_sun_comp = plant.get_node_or_null("CreateSunComponent")
	if create_sun_comp == null:
		return
	var body = plant.body
	var marker = create_sun_comp.marker_2d_create_sun
	## 发光动画（0.5s）→ 产出大阳光 → 恢复（0.5s）
	var tween = plant.create_tween()
	tween.tween_method(func(val): body.set_other_color(BodyCharacter.E_ChangeColors.CreateSunColor, val), Color(1, 1, 1), Color(2, 2, 2), 0.5)
	tween.tween_callback(func(): _spawn_big_sun(marker))
	tween.tween_method(func(val): body.set_other_color(BodyCharacter.E_ChangeColors.CreateSunColor, val), Color(2, 2, 2), Color(1, 1, 1), 0.5)
	## 等待产出动画结束
	await get_tree().create_timer(1.0).timeout
	_ultimate_plants.erase(plant)
	## 大招结束：清理粒子和高亮
	if is_instance_valid(particles):
		particles.emitting = false
		particles.queue_free()
	_restore_high_energy(plant)

## 产出一枚二倍大、面额300的阳光
func _spawn_big_sun(marker:Marker2D) -> void:
	SoundManager.play_character_SFX(&"Throw1")
	var new_sun:Sun = SceneRegistry.SUN.instantiate()
	new_sun.init_sun(300, Global.main_game.suns.to_local(marker.global_position))
	Global.main_game.suns.add_child(new_sun)
	## _ready里会按面额自动算scale(300/25=12倍)，延后覆盖为1.1倍
	new_sun.call_deferred("set", "scale", Vector2(2, 2))
	## 下落动画（照搬原版）
	var tween = new_sun.create_tween()
	tween.tween_property(new_sun, "position:y", -15, 0.3).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(new_sun, "position:y", 45, 0.6).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	new_sun.spawn_sun_tween = get_tree().create_tween()
	new_sun.spawn_sun_tween.set_parallel()
	new_sun.spawn_sun_tween.tween_subtween(tween)
	new_sun.spawn_sun_tween.tween_property(new_sun, "position:x", randf_range(-30, 30), 0.9).as_relative()
	new_sun.spawn_sun_tween.finished.connect(new_sun.on_sun_tween_finished)

## 缠绕水草施肥大招：水盆模式触发3×3束缚，水中模式只有粒子+高亮5秒
func _fertilizer_ultimate_tangle_kelp(plant:Plant000Base, particles:GPUParticles2D) -> void:
	if not is_instance_valid(plant):
		return
	var kelp = plant as Plant020Tanglekelp
	if kelp != null and kelp._is_in_water_basin():
		## 水盆模式：触发3×3范围束缚大招
		kelp.fertilizer_ultimate()
		## 大招时长1秒（后续可调）
		await get_tree().create_timer(1.0).timeout
	else:
		## 水中模式：随机拉5个水中僵尸下水，自身不死
		await kelp.water_fertilizer_ultimate()
	## 统一清理粒子和高亮
	_ultimate_plants.erase(plant)
	if is_instance_valid(particles):
		particles.emitting = false
		particles.queue_free()
	_restore_high_energy(plant)
