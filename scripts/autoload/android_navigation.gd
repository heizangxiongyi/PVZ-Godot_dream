extends Node

# 只在 Android 下由 Global 挂载。暂停时系统返回键仍然可以关闭菜单。
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false


func _notification(what: int) -> void:
	if not is_inside_tree():
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		Global.save_global_game_data()
		var scene := get_tree().current_scene
		if is_instance_valid(scene) and scene.is_node_ready() and scene.has_method("_flush"):
			scene.call("_flush")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# 系统会遍历场景树广播通知。等广播结束再切场景，避免移除正在遍历的节点。
		_back.call_deferred()


func _back() -> void:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene) or not scene.is_node_ready():
		return
	if scene.has_method("android_back"):
		scene.call("android_back")
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		focus.release_focus()
		DisplayServer.virtual_keyboard_hide()
		return
	# 复用关卡已有的退出、草稿保存及编辑模式切换逻辑。
	if scene.has_method("_return_to_menu"):
		scene.call("_return_to_menu")
		return
	if scene.has_method("_leave"):
		var cancel := InputEventKey.new()
		cancel.keycode = KEY_ESCAPE
		cancel.pressed = true
		get_viewport().push_input(cancel, true)
		return
	if scene is ChooseLevel:
		var help := scene.get_node_or_null("PanelHelp") as Control
		if help and help.visible:
			help.hide()
		else:
			scene.back_start_menu()
	elif scene is StartMenuRoot:
		for path in ["Dialog_Help", "Dialog", "StartMenuOptionDialog", "User"]:
			var popup := scene.get_node_or_null(path) as Control
			if popup and popup.visible:
				if popup.has_method("return_button_pressed"):
					popup.call("return_button_pressed")
				else:
					popup.hide()
				return
		Global.save_global_game_data()
		get_tree().quit()
	elif scene is MainGameManager:
		var menu := scene.get_node_or_null("CanvasLayerUI/All_UI/MainGameMenuOptionDialog")
		if menu is MainGameMenuOptionDialog:
			for page in menu.canvas_layer_almanac.get_children():
				if page is MainAlmanac:
					_back_almanac(page)
					return
			if menu.visible:
				menu.return_button_pressed()
			elif not get_tree().paused:
				menu.appear_menu()
	elif scene is MainAlmanac:
		_back_almanac(scene)
	elif scene is GardenManager:
		scene._on_return_start_menu_pressed()
	elif scene is StoreManager:
		scene._on_store_main_menu_button_pressed()


func _back_almanac(page: MainAlmanac) -> void:
	if page.start_page.visible:
		page._on_exit_button_pressed()
	else:
		page._on_return_button_pressed()
