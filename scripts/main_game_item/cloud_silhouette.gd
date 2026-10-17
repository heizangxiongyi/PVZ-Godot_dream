extends Node2D
class_name CloudSilhouette

## 云朵剪影：随风向飘过，移出屏幕后自动销毁
@export var move_speed: float = 30.0  ## 移动速度（像素/秒）
@export var move_direction: int = 1  ## 1=从左向右，-1=从右向左
@export var destroy_x_right: float = 1200.0  ## 向右移动时超过这个x销毁
@export var destroy_x_left: float = -500.0  ## 向左移动时低于这个x销毁

var _sprite: Sprite2D
var _base_flip_h: bool = false  ## 原始翻转状态（不随风向变）
var _is_cloud1: bool = false  ## 是否为黑云1（只有它的翻转随风向变化）

func _ready() -> void:
	_sprite = Sprite2D.new()
	add_child(_sprite)
	## 4096 = z_index 合法上限，全项目最高档：云影飘在所有游戏元素（含藤蔓、爆炸、阳光）之上
	## ⚠️ 写超过 4096 会被 Godot 判为越界并归 0，不要往上加
	z_index = 4096

func setup(texture: Texture2D, pos_y: float, speed: float, flip_h: bool = false, direction: int = 1) -> void:
	move_speed = speed
	move_direction = direction
	_base_flip_h = flip_h
	_is_cloud1 = flip_h  ## flip_h为true表示是黑云1
	if _sprite == null:
		_sprite = Sprite2D.new()
		add_child(_sprite)
	_sprite.texture = texture
	_sprite.flip_h = flip_h if direction == 1 else not flip_h
	if direction == 1:
		global_position = Vector2(-400.0, pos_y)
	else:
		global_position = Vector2(1166.0, pos_y)

## 风力变化时实时更新云朵的方向和速度；只有黑云1的翻转随风向变化
func update_wind(direction: int, speed: float) -> void:
	move_direction = direction
	move_speed = speed
	if _sprite != null and _is_cloud1:
		_sprite.flip_h = _base_flip_h if direction == 1 else not _base_flip_h

func _process(delta: float) -> void:
	global_position.x += move_speed * move_direction * delta
	if move_direction == 1 and global_position.x > destroy_x_right:
		queue_free()
	elif move_direction == -1 and global_position.x < destroy_x_left:
		queue_free()
