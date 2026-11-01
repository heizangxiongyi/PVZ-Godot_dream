extends Plant000Base
class_name Plant048CobCannon

## 前轮的植物格子
var plant_cell_next:PlantCell

## 加农炮子弹,设置其明暗交替
@onready var cob_cannon_cob: Sprite2D = $Body/BodyCorrect/CobCannon_cob
@onready var area_2d_mouse: Area2D = $Body/Area2DMouse

## 瞄准准星
@onready var cob_cannon_target: CobCannonTarget = $CobCannonTarget
## 子弹位置
@onready var marker_2d_bullet: Marker2D = $Body/BodyCorrect/Marker2DBullet

## 目标位置
var attack_target_global_pos:Vector2

## 充能cd
@export var charge_cd:float = 35
var charge_cd_timer:Timer

@export_group("动画状态")
## 是否有子弹
@export var is_bullet:= true
## 是否攻击
@export var is_attack:= false
## 是否充能
@export var is_charge := false

func ready_norm():
	super()
	cob_cannon_bright_dark()

	## 玉米加农炮种植时删除前轮的植物格子的玉米投手,同时更新前轮的植物格子的数据
	plant_cell_next = Global.main_game.plant_cell_manager.all_plant_cells[row_col.x][row_col.y+1]
	if is_instance_valid(plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm]):
		plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm].character_death_disappear()
	plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm] = self
	signal_character_death.connect(plant_cell_next.one_plant_free.bind(self))

	charge_cd_timer = Timer.new()
	charge_cd_timer.wait_time = charge_cd
	charge_cd_timer.one_shot = false
	charge_cd_timer.autostart = false
	add_child(charge_cd_timer)
	charge_cd_timer.timeout.connect(_on_charge_cd_timer_timeout)

	area_2d_mouse.visible = true


# Glove pickup: release the front-wheel cell so it is no longer occupied.
func on_take_out_plant_cell(_plant_cell: PlantCell):
	cob_cannon_target.deactivate_it()
	_clear_plant_cell_next()

# Glove drop: rebind the front-wheel cell to the new position.
func on_move_to_new_plant_cell(_old_plant_cell: PlantCell, _new_plant_cell: PlantCell):
	cob_cannon_target.deactivate_it()
	plant_cell_next = Global.main_game.plant_cell_manager.all_plant_cells[row_col.x][row_col.y+1]
	if is_instance_valid(plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm]):
		plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm].character_death_disappear()
	plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm] = self
	signal_character_death.connect(plant_cell_next.one_plant_free.bind(self))

func _clear_plant_cell_next():
	if not is_instance_valid(plant_cell_next):
		plant_cell_next = null
		return

	for connection in signal_character_death.get_connections():
		var callable: Callable = connection["callable"]
		if callable.get_object() == plant_cell_next and callable.get_bound_arguments().size() > 0 and callable.get_bound_arguments()[0] == self:
			signal_character_death.disconnect(callable)
	if plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm] == self:
		plant_cell_next.plant_in_cell[Global.PlacePlantInCell.Norm] = null
	plant_cell_next = null


func cob_cannon_bright_dark():
	# 你希望变到的 "暗" 颜色或透明度
	var bright_modulate: Color = Color(1.5, 1.5, 1.5)
	var dark_modulate: Color = Color(0.6, 0.6, 0.6)

	var tween: Tween
	# 创建并添加 Tween
	tween = create_tween()
	# 设置循环播放（往返）
	tween.set_loops()
	# Tween 属性：从 bright_modulate 到 dark_modulate，用时 1 秒
	tween.tween_property(cob_cannon_cob, "modulate", dark_modulate, 0.5)
	# 然后从 dark_modulate 回到 bright_modulate，用时 1 秒
	tween.tween_property(cob_cannon_cob, "modulate", bright_modulate, 0.5)


func _on_charge_cd_timer_timeout():
	is_charge = true

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	cob_cannon_target.signal_cannon_fire.connect(attack_start)

## 开始攻击,获取攻击位置
func attack_start(target_global_pos:Vector2):
	self.attack_target_global_pos = target_global_pos
	is_bullet = false
	is_attack = true
	is_charge = false
	charge_cd_timer.start()

## 发射子弹
func shoot_bullet():
	is_attack = false

	var bullet_cob_cannon :Bullet016CobCannon =  Global.get_bullet_scenes(Global.BulletType.Bullet016CobCannon).instantiate()
	## 子弹挂在 bullets 节点下，组件判不出归属，这里把来源传进去（统计面板记到玉米加农炮头上）
	bullet_cob_cannon.init_cannon(attack_target_global_pos, Global.make_plant_damage_source(plant_type))
	Global.main_game.bullets.add_child(bullet_cob_cannon)
	bullet_cob_cannon.global_position = marker_2d_bullet.global_position

	SoundManager.play_character_SFX("coblaunch")

## 充能完毕
func charge_end():
	is_bullet = true

#region 鼠标交互
## 鼠标是否停在炮身上。暂停期间 entered/exited 仍会回调，所以这个状态是准的，
## 恢复时靠它补一次闪烁（entered 不会重发）
var _is_mouse_hovered := false

func _on_area_2d_mouse_entered() -> void:
	_is_mouse_hovered = true
	if character_init_type != E_CharacterInitType.IsNorm:
		return
	## 暂停期间不交互：嘴里有炮弹也不再闪
	if get_tree().paused:
		return
	if is_bullet:
		body.body_light_and_dark()


func _on_area_2d_mouse_exited() -> void:
	_is_mouse_hovered = false
	if character_init_type != E_CharacterInitType.IsNorm:
		return
	body.body_light_and_dark_end()


@warning_ignore("unused_parameter")
func _on_area_2d_input_event(viewport: Node, event: InputEvent, shape_idx: int) -> void:
	## 花园模式下不触发瞄准
	if character_init_type != E_CharacterInitType.IsNorm:
		return
	## 暂停期间不触发瞄准：软暂停下格子/手持都还能收鼠标，但加农炮不该响应，
	## 否则会蹦出一个红色准星却冻在那里（准星自己的 _unhandled_input 是 PAUSABLE，暂停时收不到点击，发不出炮）
	if get_tree().paused:
		return
	## 手套模式下不触发瞄准（避免闪烁）
	if is_instance_valid(Global.main_game.hand_manager) and Global.main_game.hand_manager.curr_hm_status == 2:
		return
	## 手持南瓜头/花盆卡片时，点击玉米加农炮不触发瞄准（避免套种时出现红色准星）
	if is_instance_valid(Global.main_game.hand_manager) and Global.main_game.hand_manager.curr_hm_status == 1:
		var hm_char = Global.main_game.hand_manager.hm_character
		if is_instance_valid(hm_char) and is_instance_valid(hm_char.curr_card):
			var held_type = hm_char.curr_card.card_plant_type
			if held_type == Global.PlantType.P031Pumpkin or held_type == Global.PlantType.P034FlowerPot:
				return
	## 有子弹时左键点击,准备发射
	if is_bullet and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		cob_cannon_target.activate_it()


## 暂停状态切换。植物本体是 PAUSABLE，所以 set_pause 会正常发这两个通知。
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			## 收起准星（避免它冻在原地、让人以为还能点）
			if is_instance_valid(cob_cannon_target):
				cob_cannon_target.deactivate_it()
			## 掐掉悬停闪烁：tween 挂在 Body 上，而 Body 是软暂停的常驻 ALWAYS，
			## 不主动 kill 的话暂停期间会一直亮暗交替
			if is_instance_valid(body):
				body.body_light_and_dark_end()
		NOTIFICATION_UNPAUSED:
			## 恢复那一刻鼠标其实还留在炮身上时，补一次闪烁（entered 不会重新触发）
			if _is_mouse_hovered and is_bullet and character_init_type == E_CharacterInitType.IsNorm:
				if is_instance_valid(body):
					body.body_light_and_dark()
#endregion
