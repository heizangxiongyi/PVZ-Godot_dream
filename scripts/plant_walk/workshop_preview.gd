extends TextureRect
## 菜单沿用关卡内的木箱和终点图标。
const Props := preload("res://scripts/plant_walk/workshop_props.gd")


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture = Props.icon("box")
	var star := TextureRect.new()
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.texture = Props.icon("goal")
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.position = Vector2(31,24)
	star.size = Vector2(34,34)
	add_child(star)
