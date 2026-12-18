extends Node2D
class_name HpComponent

@onready var owner_character: Character000Base = owner

@onready var progress_bar_hp: ProgressBar = %ProgressBarHp
@onready var label_hp: Label = %LabelHp

@export var max_hp:int
## 本体受击音效
@export var sfx_be_attack_body :SoundManagerClass.TypeBeAttackSFX= SoundManagerClass.TypeBeAttackSFX.Null

## 是否可以查看血条(norm正常出战角色可以)
var is_can_look_hp:=true
## 角色是否死亡，判断是否发射死亡信号
var is_death := false

var death_hp:int = 0
var curr_hp:int:
	set(value):
		value = max(value, 0)
		curr_hp = value
		label_hp.text = str(curr_hp)
		progress_bar_hp.value = float(curr_hp) / max_hp

		## 如果血量小于死亡血量临界值,并且角色还未死亡时
		if value <= death_hp and not is_death:
			is_death = true
			## 角色死亡
			signal_hp_component_death.emit()


## 血量损失信号(curr_hp:当前血量值),给血量变化组件(僵尸\坚果\南瓜)使用
signal signal_hp_loss(curr_hp:int, is_drop:bool)
## 血量组件检测到死亡信号
signal signal_hp_component_death

func _ready() -> void:
	curr_hp = max_hp
	## 出战角色连接信号，显示血量
	if owner_character.character_init_type == Character000Base.E_CharacterInitType.IsNorm:
		if self is HpComponentZombie:
			visible = Global.display_zombie_HP_label
			Global.signal_change_display_zombie_HP_label.connect(change_display_HP_label)

		else:
			visible = Global.display_plant_HP_label
			Global.signal_change_display_plant_HP_label.connect(change_display_HP_label)
	else:
		is_can_look_hp = false
		visible = false

func change_display_HP_label(value:bool):
	if is_can_look_hp:
		visible = value

func set_death_hp(new_death_hp:int):
	self.death_hp = new_death_hp

func get_all_hp():
	return curr_hp

## attack_value(int): 掉血的值
## bullet_mode(Global.AttackMode): 伤害类型
## trigger_be_attack_SFX:=true:是否触发受击音效
## [is_drop_on_death:bool] 死亡时是否有掉落
## [is_drop_2:bool] 是否有掉落额外条件
## [element:int] 伤害元素（只有僵尸会用它给飘字上色，植物忽略）
## return bool: 返回是否死亡
## [_record_show_only] 只有僵尸血量组件（component_hp_zombie）会用到，
##   秒杀类植物传 true 以选择飘字使用的血量池；普通角色这里忽略。
func Hp_loss(attack_value:int, _bullet_mode:Global.AttackMode = Global.AttackMode.Norm, is_drop_on_death=true, trigger_be_attack_SFX:=true, is_drop_2:=true, _element:int=Global.E_DamageElement.Normal, _record_show_only:bool=false, _suppress_damage_feedback:bool=false):
	curr_hp -= attack_value
	var is_drop = not (owner.is_death and not is_drop_on_death) and is_drop_2
	signal_hp_loss.emit(curr_hp, is_drop)

	## 如果有受击音效并且触发受击音效
	if sfx_be_attack_body != SoundManager.TypeBeAttackSFX.Null and trigger_be_attack_SFX:
		SoundManager.play_be_attack_SFX(sfx_be_attack_body)

	return curr_hp == 0

## 掉血死亡
##[is_drop:bool]是否有掉落body
##[record_show_only:bool] 秒杀类植物：统计面板记飘字那个数（见 component_hp_zombie.gd 的 Hp_loss）
func Hp_loss_death(is_drop:=true, record_show_only:=false, suppress_damage_feedback:=false):
	Hp_loss(get_all_hp(), Global.AttackMode.Norm, is_drop, false, true, Global.E_DamageElement.Normal, record_show_only, suppress_damage_feedback)
