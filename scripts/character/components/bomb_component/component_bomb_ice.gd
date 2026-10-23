extends BombComponentBase
class_name BombComponentIce

@onready var bomb_effect: BombEffectBase = $BombEffect

## 原版数值：冻结 4 秒（wiki 实测 3.25），解冻后减速 10 秒（wiki 写 16）
@export var time_ice:float = 4
@export var time_decelerate: float = 10

## 爆炸特效
func _start_bomb_fx():
	bomb_effect.activate_bomb_effect()

## 爆炸冰冻所有敌人
func _bomb_all_enemy():
	EventBus.push_event("ice_all_zombie", [time_ice, time_decelerate])
