extends Node2D
class_name RealDecorItem

## 装饰道具跟随鼠标（浇水壶/肥料/杀虫剂/音乐盒）
var is_using := false

func _process(_delta: float) -> void:
	if is_using:
		global_position = get_global_mouse_position()

func change_is_using(value:bool) -> void:
	is_using = value
	visible = value
