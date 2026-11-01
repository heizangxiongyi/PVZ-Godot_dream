extends Node2D
class_name LotusVortex

## 藕花仙子大招（佛光水球）命中僵尸时，在它脚下涌出的水漩涡
##
## ⚠️ 当前**只有美术**：出现 → 自转 → 淡出 → 自毁。
##    伤害 / 挂水 / 吸附 / 减速这些实际效果一律还没做，等美术定稿再接。
##
## ── 结构 ──
##   根 Node2D   ：只负责定位（等于僵尸脚下，由生成方赋 global_position），**不缩放**；
##   子 Sprite2D ：负责尺寸缩放 + 自转 + 贴图偏移。
## 🔴 缩放必须放在 Sprite 上，不能放在根节点：根节点一缩，子节点 position 也会跟着被缩，
##    `sprite_offset` 就不再是屏幕像素（父 scale 0.31 时，写 -30 实际只上移 -9.4）。
##
## 贴图：assets/reanim/LotusFairy/vortex.png（512²，源图为 2048²，已降采样）

## 最终显示直径（px）。俯视图，等比缩放，不压扁。
## 参考：一格宽约 76px，一行高约 96px。240 ≈ 3.2 格宽。
@export var display_diameter: float = 240.0

## 贴图相对僵尸脚底的偏移（px，负 = 上）。**屏幕像素口径**，不受尺寸和入场缩放影响。
@export var sprite_offset: Vector2 = Vector2(0.0, -35.0)

## 停留多久开始淡出（秒）。0 = 永不淡出（调试用，会一直留在场上）
## 总时长 = birth_time(0.14) + life_time(4.51) + fade_out_time(0.35) = 5.0s
@export var life_time: float = 4.51
## 淡出时长（秒）
@export var fade_out_time: float = 0.35

## 入场：从 display_diameter 的多少倍开始涨到 1.0（1.0 = 不做缩放动画）
@export var birth_scale: float = 0.72
## 入场时长（秒），同时也是淡入时长
@export var birth_time: float = 0.14

## 自转一整圈需要多少秒（正数 = 顺时针，负数 = 逆时针）。0 = 不转
## 当前 -2.0 = 逆时针、每秒 180°（一圈 2 秒）
@export var spin_period: float = -2.0

@onready var sprite: Sprite2D = $Vortex

var _elapsed: float = 0.0
## 由 display_diameter 和贴图尺寸算出的基础缩放（只在 _ready 算一次）
var _base_scale: float = 1.0


func _ready() -> void:
	if not is_instance_valid(sprite):
		return
	var tex: Texture2D = sprite.texture
	if tex != null:
		var s: Vector2 = tex.get_size()
		var longest: float = maxf(s.x, s.y)
		if longest > 0.0:
			## 等比：用最长边作分母，方形贴图就是 display_diameter / 边长
			_base_scale = display_diameter / longest
	## 偏移直接吃像素：缩放挂在 Sprite 自己身上，不会把它一起缩掉
	sprite.position = sprite_offset
	## 第 0 帧就摆好：生成瞬间如果还是默认 scale 1.0，会先闪一下满尺寸的原图
	_refresh(0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	if not _refresh(_elapsed):
		queue_free()


## 按经过时间刷新缩放 / 透明度 / 自转。返回 false 表示已经该销毁了
func _refresh(t: float) -> bool:
	var alpha: float = 1.0
	var grow: float = 1.0
	if birth_time > 0.0 and t < birth_time:
		## 入场：同时淡入 + 从 birth_scale 涨到 1.0（先快后慢，涌出来的感觉）
		var k: float = t / birth_time
		alpha = k
		grow = lerpf(birth_scale, 1.0, 1.0 - (1.0 - k) * (1.0 - k))
	elif life_time > 0.0:
		## 停留期满 → 淡出
		var fade_start: float = birth_time + life_time
		if t >= fade_start:
			var f: float = (t - fade_start) / maxf(fade_out_time, 0.001)
			if f >= 1.0:
				return false
			alpha = 1.0 - f
	if is_instance_valid(sprite):
		## 缩放和自转都在 Sprite 上：等比缩放不会因为旋转而变形
		sprite.scale = Vector2.ONE * (_base_scale * grow)
		if spin_period != 0.0:
			sprite.rotation = TAU * t / spin_period
	modulate.a = alpha
	return true
