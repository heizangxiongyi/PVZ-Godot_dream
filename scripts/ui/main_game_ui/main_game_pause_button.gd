extends TextureButton
class_name MainGamePauseButton
## 关卡左下角的暂停按钮。
##
## 点击 = 暂停游戏，图标从双杠切成三角；再点一次 = 解除暂停，图标切回双杠。
## 与菜单按钮的区别：不弹出菜单窗口，只做纯暂停。
## 暂停走的是和菜单同一套 `Global.E_PauseFactor`，所以和「重新选卡」「游戏结束」
## 这些暂停因素互不覆盖 —— 谁按下的谁解除。

## 暂停中显示的图标（三角：点我继续）
@export var texture_on_paused: Texture2D = preload(
	"res://assets/image/ui/ui_main_game_menu/btn_play_circle.png"
)
## 正常游玩时显示的图标（双杠：点我暂停）
@export var texture_on_normal: Texture2D = preload(
	"res://assets/image/ui/ui_main_game_menu/btn_pause_circle.png"
)

var is_paused: bool = false


func _ready() -> void:
	## 场景树暂停后自己仍要能收点击，否则点不动、解不了暂停
	process_mode = Node.PROCESS_MODE_ALWAYS
	## 悬停变手指
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(_on_pressed)
	_apply_icon()


## 空格键也能切换，效果和点按钮完全一致（图标、音效、暂停因素都走同一入口）
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
	and (event.keycode == KEY_SPACE or event.physical_keycode == KEY_SPACE):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _on_pressed() -> void:
	toggle_pause()


## 以 `Global` 里的暂停因素为准，避免外部 `end_tree_pause_clear_all_pause_factors()`
## （过关、重新开始、返回主菜单）清空了暂停、图标却还停在三角。
func _process(_delta: float) -> void:
	var active := _is_pause_factor_active()
	if active != is_paused:
		is_paused = active
		_apply_icon()


func toggle_pause() -> void:
	is_paused = not _is_pause_factor_active()
	_apply_icon()
	if is_paused:
		Global.start_tree_pause(Global.E_PauseFactor.PauseButton)
		## 出声必须排在暂停之后（和菜单按钮同一个顺序）：先 play 再暂停的话，
		## 紧接着的暂停通知会把刚起播的播放器一起摁住 → 听不见。
		SoundManager.play_other_SFX("pause")
	else:
		## 解除暂停不出声（用户指定：只有"暂停"这一下响）
		Global.end_tree_pause(Global.E_PauseFactor.PauseButton)


func _is_pause_factor_active() -> bool:
	return Global.curr_pause_factor.get(Global.E_PauseFactor.PauseButton, false)


func _apply_icon() -> void:
	texture_normal = texture_on_paused if is_paused else texture_on_normal
