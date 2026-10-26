extends BombEffectBase
class_name BombEffectWater

## 琼浆玉露爆炸特效：水花溅射 + 水珠四散
## 主体用 splash1~4 对齐后的 4 帧序列逐帧播放
## 刻意不做白浪花，地面也不留水渍残留
##
## 爆炸的同一帧向天上抛出 3 枚水球，随机砸到附近 3 个格子
## 水球落地后复用同一个场景再播一次水花，但关掉粒子、缩到单格大小

const ANIM_BURST: StringName = &"burst"
const FADE_DURATION: float = 0.16

const ORB_SCENE: PackedScene = preload("res://scenes/fx/water_orb.tscn")
## 抛几枚
const ORB_COUNT: int = 3
## 落点范围：以爆炸格子为中心，上下各 1 行、左右各 2 列（共 3×5）
const PICK_ROWS: int = 1
const PICK_COLS: int = 2
## 起飞点相对爆炸点的偏移
const ORB_LAUNCH_OFFSET: Vector2 = Vector2(0, -46)
## 起飞点水平随机幅度，让三枚球不在同一条竖线上
const ORB_LAUNCH_SPREAD: float = 18.0

## 水球落地后的伤害（=两颗豌豆）
@export var orb_damage: int = 40
## 水球落地后的湿身时长
@export var orb_wet_time: float = 8.0

## 落地水花用：关掉两组粒子，只留水花本体
var with_particles: bool = true
## 是否抛水球（落地水花不再二次投掷）
var throw_orbs: bool = true
## 整体缩放倍率，落地水花比主爆炸小一号
var visual_scale: float = 1.0

@onready var splash: AnimatedSprite2D = $Splash
@onready var drops: GPUParticles2D = $Drops
@onready var mist: GPUParticles2D = $Mist


func activate_bomb_effect() -> void:
	super()
	if not is_equal_approx(visual_scale, 1.0):
		splash.scale *= visual_scale
	splash.play(ANIM_BURST)
	if with_particles:
		drops.emitting = true
		mist.emitting = true
	## 只有主爆炸投水球，落地水花不再投
	if throw_orbs:
		_throw_orbs()
	_play_out()


## 向上抛出 3 枚水球，随机砸向附近格子
func _throw_orbs() -> void:
	if Global.main_game == null:
		return
	var pcm: PlantCellManager = Global.main_game.plant_cell_manager
	if pcm == null:
		return
	var center_rc: Vector2i = _find_cell_index(pcm, global_position)
	if center_rc.x < 0:
		return
	var picks: Array[Vector2i] = _pick_cells(pcm, center_rc)
	## 水球落地要等 1.4~1.6 秒，那时炸弹组件的 push/pop 早退出了，
	## 所以在抛出去的这一刻就把来源记进水球里，落地结算时自己挂回去
	var orb_source: StringName = Global.get_current_damage_source()
	for rc in picks:
		var cell: PlantCell = pcm.all_plant_cells[rc.x][rc.y] as PlantCell
		if cell == null:
			continue
		var orb: WaterOrb = ORB_SCENE.instantiate() as WaterOrb
		if orb == null:
			continue
		Global.main_game.bombs.add_child(orb)
		orb.damage = orb_damage
		orb.wet_time = orb_wet_time
		orb.damage_source = orb_source
		## 落点在泳池水行时，落地特效应换成落水那套
		orb.lane = rc.x
		orb.arc_height = randf_range(300.0, 360.0)
		orb.flight_time = randf_range(1.42, 1.64)
		var from: Vector2 = global_position + ORB_LAUNCH_OFFSET + Vector2(
			randf_range(-ORB_LAUNCH_SPREAD, ORB_LAUNCH_SPREAD), 0.0)
		orb.setup(from, cell.global_position + cell.size * 0.5)


## 用爆炸点反查它自己落在哪一行哪一列（落在格子外就取最近的那个）
func _find_cell_index(pcm: PlantCellManager, point: Vector2) -> Vector2i:
	var nearest: Vector2i = Vector2i(-1, -1)
	var best: float = INF
	for r in pcm.all_plant_cells.size():
		var row: Array = pcm.all_plant_cells[r]
		for c in row.size():
			var cell: PlantCell = row[c] as PlantCell
			if cell == null:
				continue
			var rect: Rect2 = Rect2(cell.global_position, cell.size)
			if rect.has_point(point):
				return Vector2i(r, c)
			var distance: float = rect.get_center().distance_squared_to(point)
			if distance < best:
				best = distance
				nearest = Vector2i(r, c)
	return nearest


## 在中心格子周围随机挑 3 个不重复的格子（避开自己脚下，那块交给主爆炸）
## 返回 (行, 列)：行号还要传给水球，用来判断落点是不是泳池
func _pick_cells(pcm: PlantCellManager, center_rc: Vector2i) -> Array[Vector2i]:
	var pool: Array[Vector2i] = []
	for r in range(center_rc.x - PICK_ROWS, center_rc.x + PICK_ROWS + 1):
		if r < 0 or r >= pcm.all_plant_cells.size():
			continue
		var row: Array = pcm.all_plant_cells[r]
		for c in range(center_rc.y - PICK_COLS, center_rc.y + PICK_COLS + 1):
			if c < 0 or c >= row.size():
				continue
			if r == center_rc.x and c == center_rc.y:
				continue
			var cell: PlantCell = row[c] as PlantCell
			if cell != null:
				pool.append(Vector2i(r, c))
	pool.shuffle()
	var picked: Array[Vector2i] = []
	for i in mini(ORB_COUNT, pool.size()):
		picked.append(pool[i])
	return picked


## 水花播完最后一帧后整体淡出，淡出结束即销毁
func _play_out() -> void:
	await splash.animation_finished
	if not is_inside_tree():
		return
	var tween: Tween = create_tween()
	tween.tween_property(splash, "modulate:a", 0.0, FADE_DURATION)
	await tween.finished
	if is_inside_tree():
		queue_free()
