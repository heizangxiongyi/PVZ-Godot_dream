extends HpComponent
class_name HpComponentZombie
## 僵尸血量组件
@onready var progress_bar_hp_armor_2: ProgressBar = %ProgressBarHpArmor2
@onready var label_hp_armor_2: Label = %LabelHpArmor2
@onready var progress_bar_hp_armor_1: ProgressBar = %ProgressBarHpArmor1
@onready var label_hp_armor_1: Label = %LabelHpArmor1

@onready var armor_2_control: Control = %Armor2Control
@onready var armor_1_control: Control = %Armor1Control
@onready var hp_control: Control = %HpControl

@export_group("防具血量")
@export var max_hp_armor1:int
var curr_hp_armor1:int:
	set(value):
		value = max(value, 0)
		curr_hp_armor1 = value

		label_hp_armor_1.text = str(curr_hp_armor1)
		if max_hp_armor1 == 0:
			progress_bar_hp_armor_1.value = 0
		else:
			progress_bar_hp_armor_1.value = float(curr_hp_armor1) / max_hp_armor1

		if value == 0:
			armor_1_control.visible = false
			signal_armor1_death.emit()


@export var max_hp_armor2:int
var curr_hp_armor2:int:
	set(value):
		value = max(value, 0)
		curr_hp_armor2 = value

		## 血量ui显示
		label_hp_armor_2.text = str(curr_hp_armor2)
		if max_hp_armor2 == 0:
			progress_bar_hp_armor_2.value = 0
		else:
			progress_bar_hp_armor_2.value = float(curr_hp_armor2) / max_hp_armor2
		if value == 0:
			armor_2_control.visible = false
			signal_armor2_death.emit()

## 一类防具受击音效
@export var sfx_be_attack_armor1 := SoundManagerClass.TypeBeAttackSFX.Null
## 二类防具受击音效
@export var sfx_be_attack_armor2 := SoundManagerClass.TypeBeAttackSFX.Null

## 临界值状态（0为满血状态，每次到下一个状态 +1）
var curr_hp_stage:= 0
var curr_hp_stage_armor1:= 0
var curr_hp_stage_armor2:= 0

## 死亡后每4帧掉一次血
var num_frame := 0

## 本体与穿戴防具共用飘字额度。手持防具由自身剩余耐久限制，单独结算。
var damage_number_remaining: int = 0

signal signal_hp_armor1_loss(curr_hp_armor1:int, curr_hp:int, is_no_drop:bool)
signal signal_hp_armor2_loss(curr_hp_armor2:int, curr_hp:int, is_no_drop:bool)

## 一类防具死亡（掉落）信号
signal signal_armor1_death
## 二类防具死亡（掉落）信号
signal signal_armor2_death

## 僵尸掉血信号（只有僵尸使用）,参数为损失的血量值
signal signal_zombie_hp_loss(all_loss_hp:int)

func _ready() -> void:
	super()
	self.curr_hp_armor1 = max_hp_armor1
	self.curr_hp_armor2 = max_hp_armor2
	_reset_damage_number_pool()


func _reset_damage_number_pool() -> void:
	damage_number_remaining = max_hp + max_hp_armor1
	if max_hp == 270:
		damage_number_remaining -= 70


func _held_armor_position() -> Vector2:
	var marker := owner_character.get_node_or_null(^"Body/BodyCorrect/DebugBlueRect") as Node2D
	if is_instance_valid(marker):
		return marker.global_position
	return owner_character.global_position + Vector2(-40, -45)


func _physics_process(delta: float) -> void:
	if owner_character.is_death and curr_hp != 0:
		num_frame = wrapi(num_frame + 1, 0, 4)
		if num_frame == 0:
			curr_hp -= max(int(delta * 50 * 4), 1)


## 本关所有保护伞共享同一目标的在途直击量，不参与实际扣血。
var reserved_umbrella_damage := 0


func remaining_pult_hp() -> int:
	# 投掷直击和穿透溅射越过二类手持防具，一类护甲仍须打掉。
	return curr_hp + curr_hp_armor1 - death_hp


func needs_umbrella_hit() -> bool:
	return remaining_pult_hp() > reserved_umbrella_damage


func get_all_hp():
	return curr_hp_armor1 + curr_hp_armor2 + curr_hp


## [attack_value:int] 掉血的值
## [bullet_mode:Global.AttackMode]: 伤害类型
## [is_drop_on_death:bool] 死亡时是否有掉落
## [trigger_be_attack_SFX:bool]:是否触发受击音效
## [is_drop_2:bool] 是否有掉落额外条件
## [element:int] 伤害元素（Global.E_DamageElement），只用来给伤害飘字上色
## 手持防具与本体均按飘字记账，保留旧调用的参数顺序。
func Hp_loss(attack_value:int, bullet_mode : Global.AttackMode = Global.AttackMode.Norm, is_drop_on_death=true, trigger_be_attack_SFX:=true, is_drop_2:=true, element:int=Global.E_DamageElement.Normal, _record_show_only:bool = false, suppress_damage_feedback:bool = false):
	var ori_hp = get_all_hp()
	# 破损时会隐藏防具，先保存受击位置和耐久。
	var armor_before := curr_hp_armor2
	var armor_pos := _held_armor_position() if armor_before > 0 else Vector2.ZERO
	## 这一发打进来的原始攻击力（下面 match 会改写成溢出值，所以先存一份）
	var attack_original := attack_value
	## 掉血标志, 1:本体 2:一类防具 4:二类防具
	var flag_loss:int = 0
	match bullet_mode:
		## 普通子弹
		Global.AttackMode.Norm:
			# 手持防具挡住整发普通子弹，破损时多余伤害作废。
			if curr_hp_armor2 > 0:
				curr_hp_armor2 -= attack_value
				flag_loss |= 4
				attack_value = 0

			# 如果有一类防具
			if curr_hp_armor1 > 0 and attack_value > 0:
				var new_curr_hp_armor1 = curr_hp_armor1 - attack_value
				curr_hp_armor1 = new_curr_hp_armor1
				flag_loss |= 2
				if new_curr_hp_armor1 < 0:
					attack_value = -new_curr_hp_armor1
				else:
					attack_value = 0

			# 血量>0
			if curr_hp > 0 and attack_value > 0:
				flag_loss |= 1
				curr_hp -= attack_value


		## 穿透子弹,爆炸
		Global.AttackMode.Penetration:
			# 如果有二类防具，先对二类防具掉血
			if curr_hp_armor2 > 0:
				var new_curr_hp_armor2 = curr_hp_armor2 - attack_value
				curr_hp_armor2 = new_curr_hp_armor2

				flag_loss |= 4

			# 如果有一类防具
			if curr_hp_armor1 > 0 and attack_value > 0:
				var new_curr_hp_armor1 = curr_hp_armor1 - attack_value
				curr_hp_armor1 = new_curr_hp_armor1
				flag_loss |= 2
				if new_curr_hp_armor1 < 0:
					attack_value = -new_curr_hp_armor1
				else:
					attack_value = 0

			# 血量>0
			if curr_hp > 0 and attack_value > 0:

				flag_loss |= 1
				curr_hp -= attack_value

		## 真实伤害子弹
		Global.AttackMode.Real:
			# 如果有一类防具
			if curr_hp_armor1 > 0 and attack_value > 0:
				var new_curr_hp_armor1 = curr_hp_armor1 - attack_value
				curr_hp_armor1 = new_curr_hp_armor1
				flag_loss |= 2
				if new_curr_hp_armor1 < 0:
					attack_value = -new_curr_hp_armor1
				else:
					attack_value = 0

			# 血量>0
			if curr_hp > 0 and attack_value > 0:

				flag_loss |= 1
				curr_hp -= attack_value

		## 保龄球子弹
		Global.AttackMode.BowlingFront:
			# 如果是正面
			# 如果有二类防具，先对二类防具掉血
			if curr_hp_armor2 > 0:

				# 如果为正面,无溢出伤害对二类防具造成400血量
				curr_hp_armor2 -= 400
				attack_value = 0
				flag_loss |= 4

			# 如果有一类防具
			if curr_hp_armor1 > 0 and attack_value > 0:
				## 对一类防具造成无溢出伤害800
				curr_hp_armor1 -= 800
				attack_value = 0
				flag_loss |= 2

			# 血量>0
			if curr_hp > 0 and attack_value > 0:
				#若有溢出伤害或没有防具 对僵尸本体造成1800伤害
				curr_hp -= 1800
				flag_loss |= 1

		## 保龄球侧面子弹
		Global.AttackMode.BowlingSide:

			#如果是正面
			# 如果有二类防具，先对二类防具掉血，若二类防具血量<0, 修改
			if curr_hp_armor2 > 0:
				#如果为侧面,二类防具造成1800血量， 溢出伤害1800
				curr_hp_armor2 -= 1800
				attack_value = 1800
				flag_loss |= 4
			# 如果有一类防具
			if curr_hp_armor1 > 0 and attack_value > 0:
				## 对一类防具造成无溢出伤害800
				curr_hp_armor1 -= 800
				attack_value = 0
				flag_loss |= 2

			# 血量>0
			if curr_hp > 0 and attack_value > 0:
				#若有溢出伤害或没有防具 对僵尸本体造成1800伤害
				curr_hp -= 1800
				flag_loss |= 1

		## 锤子
		Global.AttackMode.Hammer:
			# 如果有二类防具，无视二类防具,
			if curr_hp_armor2 > 0:
				pass
			# 如果有一类防具
			if curr_hp_armor1 > 0 and attack_value > 0:
				## 对一类防具造成无溢出伤害800
				curr_hp_armor1 -= 900
				attack_value = 0
				flag_loss |= 2

			# 血量>0 本体代码杀
			if curr_hp > 0 and attack_value > 0:
				#若有溢出伤害或没有防具 对僵尸本体造成伤害
				curr_hp -= curr_hp
				flag_loss |= 1


	var res_hp = get_all_hp()
	var loss_hp = ori_hp - res_hp

	var is_drop = not (owner.is_death and not is_drop_on_death) and is_drop_2

	## 组件发射掉血信号,僵尸发射僵尸掉血信号给僵尸管理器处理残半刷新
	signal_zombie_hp_loss.emit(loss_hp)
	# 手持防具和本体按各自实际损失分别统计。
	var armor_loss := maxi(0, armor_before - curr_hp_armor2) if (flag_loss & 4) != 0 else 0
	var body_loss := maxi(0, int(loss_hp) - armor_loss)
	var body_damage := mini(damage_number_remaining, mini(body_loss, attack_original))
	damage_number_remaining -= body_damage
	if not suppress_damage_feedback:
		Global.record_zombie_damage(body_damage + armor_loss)
		if is_can_look_hp:
			if body_damage > 0:
				Global.spawn_damage_number(owner_character.global_position, body_damage, element)
			if armor_loss > 0:
				Global.spawn_damage_number(armor_pos, armor_loss, Global.E_DamageElement.HeldArmor)
	if flag_loss & 1:
		signal_hp_loss.emit(curr_hp, is_drop)
		## 如果有受击音效并且触发受击音效
		if sfx_be_attack_body != SoundManager.TypeBeAttackSFX.Null and trigger_be_attack_SFX:
			SoundManager.play_be_attack_SFX(sfx_be_attack_body)

	if flag_loss & 2:
		signal_hp_armor1_loss.emit(curr_hp_armor1, curr_hp, is_drop)
		## 如果有受击音效并且触发受击音效
		if sfx_be_attack_armor1 != SoundManager.TypeBeAttackSFX.Null and trigger_be_attack_SFX:
			SoundManager.play_be_attack_SFX(sfx_be_attack_armor1)

	if flag_loss & 4:
		signal_hp_armor2_loss.emit(curr_hp_armor2, curr_hp, is_drop)
		## 如果有受击音效并且触发受击音效
		if sfx_be_attack_armor2 != SoundManager.TypeBeAttackSFX.Null and trigger_be_attack_SFX:
			SoundManager.play_be_attack_SFX(sfx_be_attack_armor2)

## 小僵尸大麻烦更新僵尸血量
func update_mini_zombie_hp():
	max_hp /= 2
	max_hp_armor1 /= 2
	max_hp_armor2 /= 2

	curr_hp = max_hp
	curr_hp_armor1 = max_hp_armor1
	curr_hp_armor2 = max_hp_armor2
	_reset_damage_number_pool()

