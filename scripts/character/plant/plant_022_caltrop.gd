extends Plant000Base
class_name Plant022Caltrop

@onready var detect_component: DetectComponent = $DetectComponent

@export var attack_value:=20
@export_group("动画状态")
@export var is_attack:=false
var is_flattened := false


## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	detect_component.signal_can_attack.connect(func():is_attack = true)
	detect_component.signal_not_can_attack.connect(func():is_attack = false)

## 攻击一次
func _attack_once():
	SoundManager.play_character_SFX("Throw")
	var all_enemy_can_be_attacked = detect_component.get_all_enemy_can_be_attacked()
	for i in range(all_enemy_can_be_attacked.size() - 1, -1, -1):
		var enemy:Character000Base = all_enemy_can_be_attacked[i]
		if enemy is Zombie000Base:
			var zombie = enemy as Zombie000Base
			## 标上伤害来源（关卡结束的伤害统计）
			var prev_source := Global.push_damage_source(Global.make_plant_damage_source(plant_type))
			zombie.be_attacked_bullet(attack_value, Global.AttackMode.Real, true, true)
			Global.pop_damage_source(prev_source)

## 被压扁
## [character:Character000Base] 发动攻击的角色
func be_flattened_from_enemy(character:Character000Base):
	if not is_flattened:
		is_flattened = true
		character.be_caltrop()
		super(character)
