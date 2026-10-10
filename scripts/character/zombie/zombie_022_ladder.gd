extends Zombie000Base
class_name Zombie022Ladder

## 梯子贴图
const TEXTURE_LADDER_NORMAL := preload("res://assets/reanim/Zombie_ladder_1.png")
const TEXTURE_LADDER_DAMAGE1 := preload("res://assets/reanim/Zombie_ladder_1_damage1.png")
const TEXTURE_LADDER_DAMAGE2 := preload("res://assets/reanim/Zombie_ladder_1_damage2.png")

## 当前可以被搭梯子的植物
var plant_ladder:Plant000Base
@onready var zombie_ladder_1: Sprite2D = $Body/BodyCorrect/Ladder/Zombie_ladder_1
@onready var iron_ladder_sprite: Sprite2D = $Body/BodyCorrect/IronNode/Zombie_ladder_1
## 当前应该显示的梯子贴图（每帧强制覆盖动画设置）
var current_ladder_texture:Texture2D = TEXTURE_LADDER_NORMAL

@export_group("动画")
@export var is_place_ladder:bool=false
@export var is_drop_ladder:= false
## 搭梯子失败
@export var is_fail_ladder:=false

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	hp_component.signal_armor2_death.connect(drop_ladder)
	hp_component.signal_hp_armor2_loss.connect(_on_armor2_hp_loss)
	attack_component = attack_component as AttackComponentZombieLadder
	attack_component.signal_ladder.connect(start_ladder)

## 防具血量变化，切换梯子破损贴图
func _on_armor2_hp_loss(curr_hp_armor2:int, curr_hp:int, is_no_drop:bool):
	if is_drop_ladder:
		return
	var max_hp:float = hp_component.max_hp_armor2
	if max_hp <= 0:
		return
	var ratio:float = float(curr_hp_armor2) / max_hp
	if ratio > 0.66:
		current_ladder_texture = TEXTURE_LADDER_NORMAL
	elif ratio > 0.33:
		current_ladder_texture = TEXTURE_LADDER_DAMAGE1
	else:
		current_ladder_texture = TEXTURE_LADDER_DAMAGE2

## 每帧强制设置梯子贴图，覆盖动画系统的设置
func _process(delta:float):
	if not is_drop_ladder:
		call_deferred("_apply_ladder_texture")

func _apply_ladder_texture():
	zombie_ladder_1.texture = current_ladder_texture
	if is_instance_valid(iron_ladder_sprite):
		iron_ladder_sprite.texture = current_ladder_texture

## 梯子掉落
func drop_ladder():
	is_drop_ladder = true
	attack_component = attack_component as AttackComponentZombieLadder
	attack_component.is_can_ladder = false
	attack_component.update_is_attack_factors(true, AttackComponentBase.E_IsAttackFactors.Anim)
	## 梯子掉了，隐藏蓝色矩形
	var debug_rect = get_node_or_null("Body/BodyCorrect/DebugBlueRect")
	if debug_rect:
		debug_rect.visible = false

	move_component.update_move_factor(true, MoveComponent.E_MoveFactor.IsAnimGap)
	await get_tree().create_timer(0.2, false).timeout
	move_component.update_move_factor(false, MoveComponent.E_MoveFactor.IsAnimGap)


## 检测到可以搭梯子的植物,开始搭梯子,
func start_ladder(plant:Plant000Base):
	plant_ladder = plant
	is_place_ladder = true
	attack_component.update_is_attack_factors(false, AttackComponentBase.E_IsAttackFactors.Anim)
	is_fail_ladder = false
	SoundManager.play_character_SFX(&"ladder_zombie")

## 搭梯子,同时搭梯子动画结束
func ladder_once():
	if is_instance_valid(plant_ladder) and not plant_ladder.plant_cell.ladder and not is_drop_ladder:
		plant_ladder.plant_cell.be_ladder()
		hp_component.Hp_loss(hp_component.curr_hp_armor2, Global.AttackMode.Norm, false, false, false)
		## 梯子放下了，隐藏蓝色矩形
		var debug_rect = get_node_or_null("Body/BodyCorrect/DebugBlueRect")
		if debug_rect:
			debug_rect.visible = false
	else:
		is_fail_ladder = true
		is_place_ladder = false
	attack_component.update_is_attack_factors(true, AttackComponentBase.E_IsAttackFactors.Anim)
