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
	var cursor := preload("res://scripts/character/components/cannon_cursor.gd").new(_can_aim)
	cursor.hover_changed.connect(_on_cob_hover)
	area_2d_mouse.add_child(cursor)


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


var _cob_flash: Tween
var _cob_color := Color.WHITE

func _on_cob_hover(active: bool) -> void:
	if not is_instance_valid(cob_cannon_cob):
		return
	if not active:
		if _cob_flash:
			_cob_flash.kill()
			_cob_flash = null
			cob_cannon_cob.modulate = _cob_color
		return
	_cob_color = cob_cannon_cob.modulate
	_cob_flash = create_tween().set_loops()
	_cob_flash.tween_property(cob_cannon_cob, "modulate", Color(0.6, 0.6, 0.6), 0.5)
	_cob_flash.tween_property(cob_cannon_cob, "modulate", Color(1.5, 1.5, 1.5), 0.5)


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

func _can_aim() -> bool:
	if character_init_type != E_CharacterInitType.IsNorm or get_tree().paused or is_death:
		return false
	if not is_bullet or cob_cannon_target.is_activate or not is_instance_valid(Global.main_game):
		return false
	var hand: HandManager = Global.main_game.hand_manager
	if not is_instance_valid(hand):
		return true
	if hand.curr_hm_status == HandManager.E_HandManagerStatus.Item:
		return false
	if hand.curr_hm_status == HandManager.E_HandManagerStatus.Character:
		var held = hand.hm_character
		if is_instance_valid(held) and is_instance_valid(held.curr_card):
			return held.curr_card.card_plant_type not in [Global.PlantType.P031Pumpkin, Global.PlantType.P034FlowerPot]
	return true

func _on_area_2d_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _can_aim():
		cob_cannon_target.activate_it()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_instance_valid(cob_cannon_target):
		cob_cannon_target.deactivate_it()
