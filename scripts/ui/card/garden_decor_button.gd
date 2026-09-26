extends TextureRect
class_name GardenDecorButton

## 花园装饰道具UI按钮，点击发事件
@export var event_name: String = ""

func _on_button_pressed() -> void:
	if event_name != "":
		EventBus.push_event(event_name)

## 拿起道具后隐藏按钮上的图标（底座保留）
func hide_icon() -> void:
	for child in get_children():
		if child is Button:
			continue
		child.visible = false

## 收回道具后恢复显示图标
func show_icon() -> void:
	for child in get_children():
		if child is Button:
			continue
		child.visible = true
