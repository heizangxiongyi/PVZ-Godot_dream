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

## 字幕剩余血量：本体270的僵尸初始为真实总血量-70，其他僵尸=真实总血量
## 所有植物打它的飘字都从这里扣，扣完不再显示
var damage_number_remaining: int = 0
## 本体字幕池：只算本体血量，穿透/抛射打本体时用，最后一击飘剩余
var damage_number_remaining_body: int = 0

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
	## 总血量池：本体+防具-70（所有僵尸都用）
	var total_hp := max_hp + max_hp_armor1 + max_hp_armor2
	damage_number_remaining = total_hp - 70 if max_hp == 270 else total_hp
	## 本体池：只给手持防具（二类防具>0：铁门/报纸/梯子）用，打本体时最后一击飘剩余
	if max_hp_armor2 > 0:
		damage_number_remaining_body = max_hp - 70 if max_hp == 270 else max_hp
	else:
		damage_number_remaining_body = 0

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
## [record_show_only:bool] 统计面板记「飘字那个数」而不是真实掉血。
##   只有秒杀类（樱桃/辣椒/毁灭菇/土豆雷/倭瓜/缠绕海草/大嘴花/玉米加农炮）传 true，其它一律 false。
## return bool: 返回是否死亡
func Hp_loss(attack_value:int, bullet_mode : Global.AttackMode = Global.AttackMode.Norm, is_drop_on_death=true, trigger_be_attack_SFX:=true, is_drop_2:=true, element:int=Global.E_DamageElement.Normal, record_show_only:bool = false, suppress_damage_feedback:bool = false):
	var ori_hp = get_all_hp()
	## 打之前的本体血量（用于判断这发是否打了本体）
	var ori_curr_hp = curr_hp
	## 这一发打进来的原始攻击力（下面 match 会改写成溢出值，所以先存一份）
	var attack_original := attack_value
	## 掉血标志, 1:本体 2:一类防具 4:二类防具
	var flag_loss:int = 0
	match bullet_mode:
		## 普通子弹
		Global.AttackMode.Norm:
			# 如果有二类防具，先对二类防具掉血，若二类防具血量<0, 修改
			if curr_hp_armor2 > 0:
				var new_curr_hp_armor2 = curr_hp_armor2 - attack_value
				curr_hp_armor2 = new_curr_hp_armor2
				flag_loss |= 4
				if new_curr_hp_armor2 < 0:
					attack_value = -new_curr_hp_armor2
				else:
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
	## 穿透类去重：取实际扣血和攻击力的较小值，防止一发扣两处飘双倍
	var shown_damage: int = mini(int(loss_hp), attack_original)
	## 本体实际扣血（判断这发是否打了本体）
	var loss_body: int = ori_curr_hp - curr_hp
	var display_damage: int
	## 秒杀类植物一发同时打穿二类防具和本体（大嘴花/樱桃/倭瓜 吃铁门）时走总血量池：
	## 铁门本体池只有 200，会把「一口吞掉整只僵尸」的飘字截成 200，应该飘 1300（总池）
	var hit_armor2_too: bool = record_show_only and (flag_loss & 4) != 0
	if loss_body > 0 and damage_number_remaining_body > 0 and not hit_armor2_too:
		## 手持防具僵尸（铁门/报纸/梯子）打了本体：飘字受本体池限制，两个池子都扣
		display_damage = mini(shown_damage, damage_number_remaining_body)
		damage_number_remaining_body -= display_damage
		damage_number_remaining -= display_damage
	else:
		## 其他情况（普通僵尸/路障/铁桶等）：飘字受总血量池限制
		display_damage = mini(shown_damage, damage_number_remaining)
		damage_number_remaining -= display_damage
	## 伤害统计记账（关卡结束面板）：默认记这一发的真实掉血（本体+防具）
	## 不能用 display_damage —— 它被飘字池截断（普通僵尸池上限只有 200，
	## 路障 570），会把黄桃的 480 记成 240、甚至只剩「剩余血量」
	##
	## 秒杀类植物（record_show_only）例外：面板记**和飘字一模一样的数**。
	## 这类植物一发就把僵尸清空，飘字池那个 −70 的余量会让两个面板对不上
	## （铁桶：飘 1300、记 1370），所以干脆让统计跟着飘字走。
	## 离场清除仍然扣空血量并发送死亡/波次信号，但不属于玩家造成的伤害。
	if not suppress_damage_feedback:
		Global.record_zombie_damage(display_damage if record_show_only else int(loss_hp))
		if is_can_look_hp and display_damage > 0:
			Global.spawn_damage_number(owner_character.global_position, display_damage, element)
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

