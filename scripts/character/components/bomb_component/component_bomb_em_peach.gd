extends BombComponentBase
class_name BombComponentEMPeach
## 脉冲黄桃：5×5 电磁脉冲
##
## 和樱桃/水爆的区别 —— 不用 Area2D 碰撞框圈范围，改成按「格子距离」精确判定。
## 原因是 5×5 要的是"左右各 2 格、上下各 2 行"这种格子语义，而 Area2D 检测的是
## 各僵尸大小不一的受击框：boss 的框很宽、小鬼的框很窄，同一个矩形会一边漏判一边溢判。
##
## 伤害 = 两颗豌豆（40），走 be_attacked_bullet 的普通结算，
## 防具按「二类防具 → 一类防具 → 本体」正常扣血，不会像灰烬那样直接抹掉。

## 中心电爆（原图 120×120，放大后盖住 5 格宽）
const ELECTRIC_EXPLOSION_SCENE := preload("res://scenes/fx/electric_detonate_explosion.tscn")
## 从黄桃拉到僵尸的电磁弧
const ELECTRIC_CHAIN_ARC_SCENE := preload("res://scenes/fx/electric_chain_arc.tscn")

## 单格尺寸（与 plant_effect_008_water_orb.gd 的 CELL_SIZE 保持一致）
const CELL_SIZE := Vector2(76, 95)

## 爆炸特效的层级 —— 全项目统一 4000
##
## 原版所有炸弹（樱桃 / 土豆雷 / 寒冰菇 / 毁灭菇 / 玉米炮 / 保龄球 / 水爆 / 玩偶匣）
## 的 `BombEffect` 都继承了 `BombEffectBase`，爆炸瞬间由
## `activate_bomb_effect()` 里的 `reparent(Global.main_game.bombs)` 挂到
## **`Bombs` 节点（MainGame00Base.tscn 里写死 z_index = 4000）**，
## 所以它们的实际层级是 4000，而不是植物格子行的 +10。
##
## 黄桃的电爆不走 BombEffectBase（`ElectricDetonateExplosion` 是普通 Node2D），
## 这里手动对齐成同一个值。
const BOMB_Z_INDEX := 4000

@export_group("范围")
## 横向列范围：左右各几格。2 → 算上自己共 5 列
@export var bomb_col: int = 2
## 纵向行范围沿用基类的 bomb_lane：上下各 2 行 → 共 5 行
## （bomb_col 2 + bomb_lane 2 就是 5×5）

@export_group("特效")
## 中心电爆放大倍数
@export var center_fx_scale: float = 2.2
## 中心电爆的 y 偏移（植物锚点在脚底，往上抬到身体中部）
@export var center_fx_offset := Vector2(0, -70)
## 僵尸身上电爆放大倍数
@export var target_fx_scale: float = 1.0
## 僵尸身上电爆的 y 偏移（僵尸锚点在脚底，往身体中部抬）
@export var target_fx_offset := Vector2(0, -55)


## 音效由中心 electric_detonate_explosion 自带的 AudioStreamPlayer 播放
## （pitch_scale=2.0 的电子味爆炸），这里不重复播，否则两套爆炸声会叠在一起
func _play_bome_sfx() -> void:
	pass


## 爆炸特效：黄桃脚下放一个放大的电爆
func _start_bomb_fx() -> void:
	var plant := owner as Plant000Base
	if plant == null:
		return
	_spawn_explosion(plant.global_position + center_fx_offset,
		plant.lane, center_fx_scale, true)


## 范围内所有僵尸：吃 40 伤害 + 每人拉一道电弧 + 一个小电爆
func _bomb_all_enemy() -> void:
	var plant := owner as Plant000Base
	if plant == null:
		return
	var targets := _collect_targets(plant)
	if targets.is_empty():
		return

	## 先统一结算，再统一播特效 —— 免得先播特效的僵尸中途被别的效果改位置
	for zombie in targets:
		zombie.be_attacked_bullet(bomb_value, Global.AttackMode.Norm, true, true)

	for zombie in targets:
		if not is_instance_valid(zombie):
			continue
		_spawn_arc(plant, zombie)
		_spawn_explosion(zombie.global_position + target_fx_offset,
			zombie.lane, target_fx_scale, false)


## 圈出 5 列 × 5 行内的僵尸
func _collect_targets(plant: Plant000Base) -> Array[Zombie000Base]:
	var targets: Array[Zombie000Base] = []
	var main_game := Global.main_game
	if not is_instance_valid(main_game) or not is_instance_valid(main_game.zombie_manager):
		return targets

	for zombie: Zombie000Base in main_game.zombie_manager.all_zombies_1d:
		if not is_instance_valid(zombie) or zombie.is_death:
			continue
		## 按「该状态能不能被打」过滤（地下/空中等，与子弹同一套规则）
		if not (zombie.curr_be_attack_status & can_attack_zombie_status):
			continue
		if not is_in_range(zombie.global_position.x, zombie.lane,
				plant.global_position.x, plant.lane):
			continue
		targets.append(zombie)

	return targets


## 范围判定：横 bomb_col 格、纵 bomb_lane 行（默认各 2 → 5×5）
## 单独拆出来是为了能脱离场景直接验边界
func is_in_range(zombie_x: float, zombie_lane: int,
		center_x: float, center_lane: int) -> bool:
	if absi(zombie_lane - center_lane) > bomb_lane:
		return false
	## 5 列宽 = 380，半径 190
	var half_width := CELL_SIZE.x * (bomb_col * 2 + 1) * 0.5
	return absf(zombie_x - center_x) <= half_width


## 生成一个电爆特效
## [param with_sound] 只有中心那个播声音，僵尸身上的静音
func _spawn_explosion(pos: Vector2, display_lane: int, fx_scale: float,
		with_sound: bool) -> void:
	var root := _get_effect_root(display_lane)
	if root == null:
		return
	var fx: ElectricDetonateExplosion = ELECTRIC_EXPLOSION_SCENE.instantiate()
	fx.play_sound = with_sound
	fx.scale = Vector2(fx_scale, fx_scale)
	## 全项目爆炸统一 4000（Bombs 节点的层级）
	## z_as_relative=false 必须设：万一把它挂到带 z 的父节点下，
	## 相对叠加会让 4000 变成 4000+，超过 4096 会静默归 0（掉到最底层）
	fx.z_index = BOMB_Z_INDEX
	fx.z_as_relative = false
	root.add_child(fx)
	fx.global_position = pos


## 从黄桃拉一道电弧到僵尸
func _spawn_arc(plant: Plant000Base, zombie: Zombie000Base) -> void:
	var root := _get_effect_root(zombie.lane)
	if root == null:
		return
	var arc: ElectricChainArc = ELECTRIC_CHAIN_ARC_SCENE.instantiate()
	root.add_child(arc)
	## 电弧和电爆用同一层（4000），否则电爆在顶层、电弧还在行内，
	## 电弧会被整片爆炸完全盖住，等于白拉
	arc.setup(plant.global_position, zombie.global_position, zombie.lane,
		BOMB_Z_INDEX)


## 特效挂载点：优先跟原版炸弹一样挂到 `Bombs`（z=4000）；
## 图鉴/花园里没有 main_game 时退回到 ZombiesRoot，
## 再退回当前场景，最后兜底挂植物父节点
func _get_effect_root(display_lane: int) -> Node:
	var main_game := Global.main_game
	if is_instance_valid(main_game):
		if is_instance_valid(main_game.bombs):
			return main_game.bombs
		if is_instance_valid(main_game.zombie_manager):
			return main_game.zombie_manager.zombies_root
	if is_inside_tree() and get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent()
