extends AnimComponentBase
class_name AnimComponentSpriteFrames
## 用 AnimatedSprite2D 做动画的角色（没有 AnimationTree）使用的动画组件
## 琼浆玉露使用：逐帧图直接放在 AnimatedSprite2D 上，不需要 AnimationPlayer + 状态机

## 动画节点：植物本体唯一的 AnimatedSprite2D
@onready var sprite: AnimatedSprite2D = $"../Body/BodyCorrect/ArtRoot/Anim_idle"

func _ready() -> void:
	if sprite == null:
		push_warning("AnimComponentSpriteFrames: 找不到 AnimatedSprite2D")
		return
	animation_origin_speed = 1.0

## 更新动画速度(根据速度倍率)。AnimatedSprite2D 的 speed_scale 本身就是倍率
func owner_update_speed(speed_factor_product: float) -> void:
	if sprite == null:
		return
	sprite.speed_scale = speed_factor_product

## 更新动画速度(直接指定倍率)
func update_anim_speed_scale(speed_scale: float) -> void:
	if sprite == null:
		return
	sprite.speed_scale = speed_scale

## 停止动画
func stop_anim() -> void:
	if sprite == null:
		return
	sprite.pause()

## 恢复动画
func resume_anim() -> void:
	if sprite == null:
		return
	sprite.play()
