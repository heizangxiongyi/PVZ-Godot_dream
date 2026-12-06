extends Node2D
class_name Pool

## 临时调试开关：显示真正用于入水判定的池塘碰撞范围。
## 调试结束后设为 false 即可关闭，不影响任何碰撞逻辑。

@onready var pool_drop: ColorRect = $Pool/PoolDrop

@onready var pool_base: Sprite2D = $PoolBase
@onready var pool: Sprite2D = $Pool
## 泳池白天图片
const POOL_BASE = preload("res://assets/image/background/pool_base.jpg")
const POOL = preload("res://assets/image/background/pool.jpg")

## 泳池黑夜图片
const POOL_BASE_NIGHT = preload("res://assets/image/background/pool_base_night.jpg")
const POOL_NIGHT = preload("res://assets/image/background/pool_night.jpg")

## 基础水面是否为白天版本（init_pool 时确定）
var _base_is_day: bool = true
## 对立昼夜水面（懒创建，放在下层不透明垫底）
var _alt_base: Sprite2D = null
var _alt_pool: Sprite2D = null
var _alt_created: bool = false


func _ready() -> void:
	var water_area := get_node_or_null("PoolArea2D") as Area2D
	if is_instance_valid(water_area):
		water_area.add_to_group("pvz_water_collision_areas")


func init_pool(game_para:ResourceLevelData):
	## 重置昼夜水面状态（重新开始时清理旧的对立水面和透明度）
	if is_instance_valid(_alt_base):
		_alt_base.queue_free()
	_alt_base = null
	if is_instance_valid(_alt_pool):
		_alt_pool.queue_free()
	_alt_pool = null
	_alt_created = false
	## 重置基础水面透明度
	pool_base.modulate.a = 1.0
	if pool.material != null:
		pool.material.set("shader_parameter/alpha", 1.0)
	match game_para.game_BG:
		ResourceLevelData.GameBg.Pool:
			pool_base.texture = POOL_BASE
			pool.texture = POOL
			_base_is_day = true
		ResourceLevelData.GameBg.Fog:
			pool_base.texture = POOL_BASE_NIGHT
			pool.texture = POOL_NIGHT
			_base_is_day = false

	if game_para.is_rain:
		pool_drop.visible = true
		var mat := pool_drop.material
		match game_para.game_BG:
			ResourceLevelData.GameBg.Pool:
				mat.set("shader_parameter/drop_color", Color(0.0, 0.914, 0.941, 1.0))
			ResourceLevelData.GameBg.Fog:
				mat.set("shader_parameter/drop_color", Color(0.0, 0.502, 0.773, 1.0))
	else:
		pool_drop.visible = false

## 懒创建对立昼夜水面（通过节点顺序放在基础水面下层，始终不透明）
func _ensure_alt_water() -> void:
	if _alt_created:
		return
	_alt_created = true
	var alt_base_tex: Texture2D = POOL_BASE_NIGHT if _base_is_day else POOL_BASE
	var alt_pool_tex: Texture2D = POOL_NIGHT if _base_is_day else POOL
	## 对立 PoolBase
	_alt_base = Sprite2D.new()
	_alt_base.texture = alt_base_tex
	_alt_base.position = pool_base.position
	add_child(_alt_base)
	move_child(_alt_base, pool_base.get_index())
	## 对立 Pool：复制独立 shader 材质，同步位置和缩放
	_alt_pool = Sprite2D.new()
	_alt_pool.texture = alt_pool_tex
	if pool.material != null:
		_alt_pool.material = pool.material.duplicate()
	_alt_pool.position = pool.position
	_alt_pool.scale = pool.scale
	add_child(_alt_pool)
	move_child(_alt_pool, pool.get_index())

func _process(_delta:float) -> void:
	if not is_instance_valid(Global.main_game):
		return
	_ensure_alt_water()
	## 基础水面透明度：白天基础=昼夜系数，黑夜基础=1-昼夜系数
	var f: float = Global.main_game._daynight_factor
	var base_a: float = f if _base_is_day else (1.0 - f)
	## 天气变暗染色（阴天/雨天/雪天压暗水面，和陆地一致）
	var tint: Color = Global.main_game.get_water_weather_tint()
	## PoolBase 是普通 Sprite：RGB=天气染色，a=昼夜透明度
	pool_base.modulate = Color(tint.r, tint.g, tint.b, base_a)
	## Pool 带 ShaderMaterial，用 shader 的 alpha 和 weather_tint 参数
	if pool.material != null:
		pool.material.set("shader_parameter/alpha", base_a)
		pool.material.set("shader_parameter/weather_tint", tint)
	## 对立水面在下层，始终不透明，同样应用天气染色
	_alt_base.modulate = Color(tint.r, tint.g, tint.b, 1.0)
	if _alt_pool.material != null:
		_alt_pool.material.set("shader_parameter/alpha", 1.0)
		_alt_pool.material.set("shader_parameter/weather_tint", tint)
