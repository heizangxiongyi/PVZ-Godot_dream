extends Sprite2D
class_name CobCannonTarget

var is_activate:= false

## 加农炮攻击信号
signal signal_cannon_fire(target_global_pos:Vector2)


func _process(_delta: float) -> void:
	if is_activate:
		global_position = get_global_mouse_position()

func _unhandled_input(event):
	## 激活状态下
	if is_activate:
		## 左键点击
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			signal_cannon_fire.emit(global_position)
			deactivate_it()

		## 右键点击
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			deactivate_it()



func _exit_tree():
	## 节点被移除时确保取消订阅，避免EventBus残留
	if EventBus.is_connected("main_game_click_card", _on_ui_event):
		EventBus.unsubscribe("main_game_click_card", _on_ui_event)
	if EventBus.is_connected("main_game_click_shovel", _on_ui_event):
		EventBus.unsubscribe("main_game_click_shovel", _on_ui_event)
	if EventBus.is_connected("main_game_click_glove", _on_ui_event):
		EventBus.unsubscribe("main_game_click_glove", _on_ui_event)


func activate_it():
	is_activate = true
	visible = true
	## 订阅UI事件：点击卡片、铲子、手套时取消瞄准
	EventBus.subscribe("main_game_click_card", _on_ui_event)
	EventBus.subscribe("main_game_click_shovel", _on_ui_event)
	EventBus.subscribe("main_game_click_glove", _on_ui_event)

func deactivate_it():
	is_activate = false
	visible = false
	## 取消订阅UI事件
	if EventBus.is_connected("main_game_click_card", _on_ui_event):
		EventBus.unsubscribe("main_game_click_card", _on_ui_event)
	if EventBus.is_connected("main_game_click_shovel", _on_ui_event):
		EventBus.unsubscribe("main_game_click_shovel", _on_ui_event)
	if EventBus.is_connected("main_game_click_glove", _on_ui_event):
		EventBus.unsubscribe("main_game_click_glove", _on_ui_event)


## UI被点击时取消瞄准
func _on_ui_event(_payload = null):
	if is_activate:
		deactivate_it()

