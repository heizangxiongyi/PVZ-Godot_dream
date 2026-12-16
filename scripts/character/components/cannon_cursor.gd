extends Node

signal hover_changed(active: bool)

var _available: Callable
var _showing := false

func _init(available: Callable):
	_available = available
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready():
	var zone := get_parent() as Area2D
	zone.mouse_entered.connect(set_process.bind(true))
	zone.mouse_exited.connect(_leave)
	set_process(false)

func _process(_delta: float):
	if not get_tree().paused and get_parent().is_visible_in_tree() and _available.call():
		# 草坪格子的按钮会重设光标，悬停期间持续更新。
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
		if not _showing:
			_showing = true
			hover_changed.emit(true)
	else:
		_restore()

func _leave():
	set_process(false)
	_restore()

func _exit_tree():
	_restore()

func _restore():
	if not _showing:
		return
	_showing = false
	hover_changed.emit(false)
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered and hovered.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	else:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
