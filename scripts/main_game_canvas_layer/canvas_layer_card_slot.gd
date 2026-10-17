extends CanvasLayer
class_name CanvasLayerCardSlot

## 卡槽的两种层级，对齐参考实现（PVZ-Godot-Dream v1.3.0）
##
## 10 = 悬停置顶 / 选卡准备阶段：高于默认画布(0)，卡片浮在游戏内容之上能看清能点；
##      但低于 CanvasLayerTemp(20)，所以手持的铲子、叶绿素永远压在卡槽之上。
## -1 = 游戏进行中 / 鼠标离开：低于默认画布(0)，整个游戏世界（植物、僵尸、小推车）
##      都画在卡槽上面 → 第一行僵尸会挡住卡槽（原版效果）；
##      同时仍高于背景 CanvasLayerBG(-10)，不会掉到背景下面去。
const CARD_SLOT_LAYER_FRONT := 10
const CARD_SLOT_LAYER_MAIN_GAME := -1

@onready var card_slot_root: CardSlotRoot = %CardSlotRoot


func _ready() -> void:
	Global.signal_change_card_slot_top_mouse_focus.connect(card_slot_top_mouse_focus)
	card_slot_root.mouse_entered.connect(_on_bg_mouse_entered)
	card_slot_root.mouse_exited.connect(_on_bg_mouse_exited)
	EventBus.subscribe("main_game_progress_update", _on_main_game_progress_update)

#region 卡槽处于焦点时置顶
func _on_bg_mouse_entered() -> void:
	## 记录鼠标是否在卡槽UI上
	Global.is_mouse_on_card_slot = true
	if Global.card_slot_top_mouse_focus and Global.main_game.main_game_progress == MainGameManager.E_MainGameProgress.MAIN_GAME:
		# 鼠标进入时，提高layer，保证卡片浮在游戏内容之上
		layer = CARD_SLOT_LAYER_FRONT

func _on_bg_mouse_exited() -> void:
	## 记录鼠标是否在卡槽UI上
	Global.is_mouse_on_card_slot = false
	if Global.card_slot_top_mouse_focus and Global.main_game.main_game_progress == MainGameManager.E_MainGameProgress.MAIN_GAME:
		# 鼠标离开时，恢复原始层级，让僵尸重新能挡住卡槽
		layer = CARD_SLOT_LAYER_MAIN_GAME

## 修改控制台按钮时
## 植物卡槽取消置顶,取消鼠标焦点卡槽置顶时
func card_slot_top_mouse_focus():
	if not Global.card_slot_top_mouse_focus and Global.main_game.main_game_progress == MainGameManager.E_MainGameProgress.MAIN_GAME:
		layer = CARD_SLOT_LAYER_MAIN_GAME

#endregion

## 当主游戏场景进度更新时
func _on_main_game_progress_update(main_game_progress:MainGameManager.E_MainGameProgress):
	match main_game_progress:
		MainGameManager.E_MainGameProgress.NONE, MainGameManager.E_MainGameProgress.GAME_OVER:
			pass
		MainGameManager.E_MainGameProgress.CHOOSE_CARD,MainGameManager.E_MainGameProgress.PREPARE, MainGameManager.E_MainGameProgress.RE_CHOOSE_CARD:
			layer = CARD_SLOT_LAYER_FRONT
		MainGameManager.E_MainGameProgress.MAIN_GAME:
			layer = CARD_SLOT_LAYER_MAIN_GAME
