extends Node2D
class_name WaterOrb

## 琼浆玉露爆炸时向上抛出的水球
## 抛物线飞向随机格子，只砸地面、不追僵尸
## 落地那一帧溅起水花，并单独结算那一格的伤害与湿身

## 落地水花复用主爆炸那套 4 帧序列，只关掉粒子
## 这里刻意用运行时 load：bomb_water.tscn 挂的正是投掷本水球的那个脚本，
## 两个场景互相 preload 会形成循环引用
const LAND_FX_PATH: String = "res://scenes/fx/bomb_water.tscn"
static var _land_fx: PackedScene = null

## 格子尺寸（scenes/ui/plant_cell.tscn 实测 76×95）
const CELL_SIZE: Vector2 = Vector2(76, 95)
## 格子中心到地面线的纵向距离（植物落脚线在格子顶下方 91，中心在 47.5）
const GROUND_FROM_CENTER: float = 43.5
## 水球半径，让球底刚好压到地面线
const ORB_RADIUS: float = 27.5
## 与炸弹组件一致的僵尸受击层
const ZOMBIE_MASK: int = 2068
## 落地水花相对主爆炸的缩放：原 0.45 → 实际 112×36px 偏小，定 0.6 → 150×49px
const SPLASH_SCALE: float = 0.6
## 落地水声，与主爆炸同一条（SoundManager 里 water_bomb → zombiesplash.ogg）
const LAND_SFX: StringName = &"water_bomb"

## 泳池/迷雾关卡的水行（与 hail_stone.gd 的判定一致）
const WATER_LANES: Array[int] = [2, 3]
## 落水特效：直接借冰雹落水那套 splash.tscn（4 张水花 + 双水环，0.72s）
const WATER_SPLASH_PATH: String = "res://scenes/item/game_scenes_item/splash.tscn"
## 借来的水花原生约 105px 宽，放大到 1.3 ≈ 136px，与地面水花 150px 观感接近
const WATER_SPLASH_SCALE: float = 1.3
## 落水特效整体上抬（像素）：水面比地面线高，往上挪一点才不会陷进水里
const WATER_SPLASH_RAISE_Y: float = 10.0
static var _water_splash: PackedScene = null

## 飞行时长（与西瓜投手一致 1.42~1.64，投掷方会逐枚随机覆盖）
@export var flight_time: float = 1.5
## 抛物线拱高，数值越大抛得越高
@export var arc_height: float = 330.0
## 飞行时的自转速度
@export var spin_speed: float = 3.0
## 落地水声相对主爆炸的音量（dB）：与主爆炸完全一致（+6 dB = 振幅 ×2）
@export var land_sfx_volume_db: float = 6.0
## 落地水声的音高随机区间，避免三声一模一样像复读
@export var land_sfx_pitch_range: Vector2 = Vector2(0.90, 1.10)

## 落地结算用，由投掷方赋值
var damage: int = 40
var wet_time: float = 8.0
var can_attack_zombie_status: int = 63
## 落地伤害归谁（伤害来源 key，由投掷方在生成时写入，通常是玉露自己）。
## 水球要飞 1.4~1.6 秒才结算，那时投掷方的 push/pop 早退出了，所以自己存一份
var damage_source: StringName = &""
## 目标格子所在行（0~5），由投掷方赋值，用于判断是不是落在水面
var lane: int = 0

var _from: Vector2 = Vector2.ZERO
var _cell_center: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _landed: bool = false


## from: 起飞点（世界坐标）  cell_center: 目标格子中心（世界坐标）
func setup(from: Vector2, cell_center: Vector2) -> void:
	_from = from
	_cell_center = cell_center
	global_position = from


func _process(delta: float) -> void:
	if _landed:
		return
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(flight_time, 0.01), 0.0, 1.0)
	## 球底刚好压在格子地面线上
	var land_center: Vector2 = _cell_center + Vector2(0.0, GROUND_FROM_CENTER - ORB_RADIUS)
	var pos: Vector2 = _from.lerp(land_center, t)
	## 二次式竖直拱起：t=0 与 t=1 时偏移为 0，中间最高
	pos.y -= 4.0 * arc_height * t * (1.0 - t)
	global_position = pos
	rotation += delta * spin_speed
	if t >= 1.0:
		_land()


func _land() -> void:
	_landed = true
	_play_land_sfx()
	if _is_water_cell():
		_spawn_water_splash()
	else:
		_spawn_splash()
	_hit_zombies_in_cell()
	queue_free()


## 泳池/迷雾关卡的水行（第 3、4 行，索引 2、3）
func _is_water_cell() -> bool:
	if Global.main_game == null:
		return false
	var bg: int = Global.main_game.game_para.game_BG
	var is_pool: bool = (bg == ResourceLevelData.GameBg.Pool) or (bg == ResourceLevelData.GameBg.Fog)
	return is_pool and WATER_LANES.has(lane)


## 落水特效：借用冰雹落水那套 splash.tscn
## 它自带的落水音效由 play_sound 关掉，落地声统一走本脚本那条
func _spawn_water_splash() -> void:
	if Global.main_game == null:
		return
	var parent: Node2D = Global.main_game.bombs
	if parent == null:
		return
	if _water_splash == null:
		_water_splash = load(WATER_SPLASH_PATH) as PackedScene
	if _water_splash == null:
		return
	var fx: Node2D = _water_splash.instantiate() as Node2D
	if fx == null:
		return
	## Bombs 自身 z=4000，而 splash.gd 里写死 z_index=500；
	## 默认 z_as_relative 下会算成 4500，超过 4096 上限会静默归 0 → 被所有东西挡住。
	## 这里关掉相对层级，让 500 作为绝对值生效（植物 10~210、僵尸 30~280 之上）
	fx.z_as_relative = false
	fx.set("play_sound", false)
	fx.scale = Vector2(WATER_SPLASH_SCALE, WATER_SPLASH_SCALE)
	parent.add_child(fx)
	fx.global_position = _cell_center + Vector2(0.0, GROUND_FROM_CENTER - WATER_SPLASH_RAISE_Y)


## 落地水声：用独立播放器，绕开音效池的「25 物理帧内不可重复」
## 三枚球落点时间挨得很近，走普通池会被吞掉一两声（zombie_manager 的电豌豆也是这么做的）
func _play_land_sfx() -> void:
	var stream: AudioStream = null
	var entry = SoundManager.SFXCharacterMap.get(LAND_SFX, null)
	if entry is Array:
		stream = (entry as Array).pick_random()
	elif entry is AudioStream:
		stream = entry
	if stream == null:
		return
	var pitch: float = randf_range(land_sfx_pitch_range.x, land_sfx_pitch_range.y)
	SoundManager.play_sfx_dedicated(stream, pitch, land_sfx_volume_db)


## 落地水花：同一个场景实例，关粒子 + 缩到单格大小
func _spawn_splash() -> void:
	if Global.main_game == null:
		return
	var parent: Node2D = Global.main_game.bombs
	if parent == null:
		return
	if _land_fx == null:
		_land_fx = load(LAND_FX_PATH) as PackedScene
	if _land_fx == null:
		return
	## 刻意不写成 BombEffectWater 类型：它会反向依赖本脚本，形成循环引用
	var fx = _land_fx.instantiate()
	if fx == null:
		return
	fx.with_particles = false
	fx.throw_orbs = false
	fx.visual_scale = SPLASH_SCALE
	## 直接挂到 Bombs（z=4000），activate 里再 reparent 到同一个父节点是无害的
	parent.add_child(fx)
	fx.global_position = _cell_center + Vector2(0.0, GROUND_FROM_CENTER)
	fx.activate_bomb_effect()


## 只结算落点这一格，范围正好一格大小
func _hit_zombies_in_cell() -> void:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space == null:
		return

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = CELL_SIZE
	var params: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	params.shape = shape
	params.transform = Transform2D(0.0, _cell_center)
	params.collision_mask = ZOMBIE_MASK
	params.collide_with_areas = true
	params.collide_with_bodies = false

	var hits: Array[Dictionary] = space.intersect_shape(params, 64)
	## 僵尸有两个受击检测框，同一只可能被查到两次
	var done: Array[Zombie000Base] = []
	for hit in hits:
		var area: Area2D = hit.get("collider") as Area2D
		if area == null:
			continue
		var zombie: Zombie000Base = area.owner as Zombie000Base
		if zombie == null or done.has(zombie):
			continue
		## 🔴 只结算落点这一行：僵尸受击胶囊高 100、从脚底往上伸，
		##    站在下一行的僵尸，框顶会捅进本格的 y 范围里，intersect_shape 照样命中它，
		##    表现出来就是「单格伤害延伸到了下一行」。这里按行归属再筛一道。
		if zombie.lane != lane:
			continue
		if not (zombie.curr_be_attack_status & can_attack_zombie_status):
			continue
		done.append(zombie)
		## 和豌豆一样的结算路径，不走 be_bomb（那条会变成灰烬）
		## 伤害归抛出水球的那株植物（玉露）
		var prev_source := Global.push_damage_source(damage_source)
		## 与主爆炸同一口径：穿透模式，二类防具（铁门/报纸/梯子）和本体各吃一份，
		## 飘字去重只飘一份、统计记两份（见 component_hp_zombie.Hp_loss）。
		zombie.be_attacked_bullet(damage, Global.AttackMode.Penetration, true, true, Global.E_DamageElement.Water)
		Global.pop_damage_source(prev_source)
		if is_instance_valid(zombie) and not zombie.is_death:
			zombie.be_wet(wet_time)
