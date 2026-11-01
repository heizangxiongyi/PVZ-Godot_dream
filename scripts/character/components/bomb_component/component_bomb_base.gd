extends ComponentNormBase
class_name BombComponentBase

## 爆炸检测区域,部分爆炸组件(火爆辣椒\寒冰菇)没有
## 爆炸检测区域检测敌人的受击检测框而不是受击真实框,角色移动y时,更新爆炸组件位置,更新检测框位置
@onready var area_2d_bomb: Area2D = get_node_or_null("Area2DBomb")

## 爆炸的行范围，-1 表示所有行，0表示当前行，1表示包含上下一行
@export var bomb_lane:int=-1
## 爆炸伤害
@export var bomb_value:int = 1800
## 是否为灰烬炸弹（非土豆雷）
@export var is_cherry_bomb:= true
## 统计面板记「飘字那个数」而不是真实掉血。
## 只给秒杀类打开（樱桃炸弹 / 土豆地雷 / 毁灭菇 / 火爆辣椒 / 玉米加农炮），
## 玉露水球这类「一下打不死」的保持关闭。
@export var record_show_only:bool = false
## 死亡时是否自动引爆
@export var is_auto_bomb_in_death:bool = true
## 已经爆炸过，植物死亡时检测是否爆炸过，若没有且死亡时爆炸，则爆炸
var is_bomb:= false
@export_group("攻击范围")
## 可以攻击的敌人状态
@export_flags("1 正常", "2 悬浮", "4 地刺", "8 低矮") var can_attack_plant_status:int = 15
@export_flags("1 正常", "2 跳跃", "4 水下", "8 空中", "16 地下", "32 跳入泳池") var can_attack_zombie_status:int = 1

@export_group("爆炸音效")
## 攻击音效名字
@export var bomb_sfx:StringName = &"CherryBomb"

## 爆炸一次信号,毁灭菇使用
signal signal_bomb_once

## 死亡时判断是否爆炸过
func judge_death_bomb():
	if is_enabling and not is_bomb and is_auto_bomb_in_death:
		bomb_once()

## 爆炸一次
func bomb_once():
	## 可以爆炸并且还没爆炸
	if is_enabling and not is_bomb:
		is_bomb = true
		## 标上伤害来源（关卡结束的伤害统计）：炸弹组件的 owner 就是它所属的植物。
		## push 要包住 _start_bomb_fx() —— 有的爆炸特效会顺手生成延时结算的东西
		## （玉露的水球就是，特效里抛出去、1.5 秒后才砸下来结算），
		## 那类东西得在创建的那一刻就把来源记到自己身上
		var prev_source := Global.push_damage_source(_damage_source_key())
		_play_bome_sfx()
		_start_bomb_fx()
		_bomb_all_enemy()
		Global.pop_damage_source(prev_source)
		signal_bomb_once.emit()

## 统计面板归属：非植物 owner 的炸弹（玉米加农炮的子弹）由发射方写入；
## 留空则按 owner 判断（植物→plant_xx，其余→other）
var damage_source: StringName = &""

## 这次爆炸算哪个植物造成的（寒冰菇/辣椒等走事件的也靠这段上下文归到植物头上）
func _damage_source_key() -> StringName:
	if damage_source != &"":
		return damage_source
	if owner is Plant000Base:
		return Global.make_plant_damage_source((owner as Plant000Base).plant_type)
	return Global.DAMAGE_SOURCE_OTHER

## 播放音效
func _play_bome_sfx():
	## 播放音效
	SoundManager.play_character_SFX(bomb_sfx)

## 爆炸特效
func _start_bomb_fx():
	pass

## 炸死所有敌人
func _bomb_all_enemy():
	pass

## 更新爆炸巨剑位置
func update_component_y(move_y:float):
	position.y += move_y
	if is_instance_valid(area_2d_bomb):
		area_2d_bomb.position.y -= move_y
