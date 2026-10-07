extends Node2D
class_name CloudSilhouette

## 云朵剪影：从左到右飘过，移出屏幕后自动销毁
@export var move_speed: float = 30.0  ## 移动速度（像素/秒）
@export var destroy_x: float = 1200.0  ## 超过这个x坐标后销毁

var _sprite: Sprite2D

func _ready() -> void:
	_sprite = Sprite2D.new()
	add_child(_sprite)
	z_index = 1000  ## 在植物上方

func setup(texture: Texture2D, pos_y: float, speed: float, flip_h: bool = false) -> void:
	move_speed = speed
	if _sprite == null:
		_sprite = Sprite2D.new()
		add_child(_sprite)
	_sprite.texture = texture
	_sprite.flip_h = flip_h
	global_position = Vector2(-texture.get_width() * 0.5, pos_y)

func _process(delta: float) -> void:
	global_position.x += move_speed * delta
	if global_position.x > destroy_x:
		queue_free()
