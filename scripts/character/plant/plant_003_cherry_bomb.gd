extends Plant000Base
class_name Plant003CherryBomb

@onready var bomb_component: BombComponentBase = %BombComponent
@onready var anim_tree: AnimationTree = $AnimationTree

## 暂停中种下：爆炸挂起，等解除暂停再演（见 _process）
var _pending_explode := false


## 普通出战
## ⚠️ 这里必须重写，不能只靠 AnimationTree 自己跑：
## 状态机的过渡条件用的是 is_show / is_idle 两个变量，而种下那一刻
##   add_child（AnimationTree 激活，此时 is_show 默认 false）→ ready_norm（is_idle 置 false）
## 状态机会一路直奔 CherryBomb_explode。未暂停时这是对的（种下就炸）；
## 但软暂停下动画不推进，画面就停在场景保存时的静态姿态 ——
## Anim_explode 默认 visible=true、拆件位置也是 explode 起手那一帧，
## 看起来就是"种下的瞬间直接胀大但没炸"。
## 所以暂停中种下时先把它装成展示态（is_show/is_idle 都为 true → idle 循环），
## 并且**一帧都不让它自己跑**：靠手动 advance 一次性把 idle 第 0 帧写进贴图。
func ready_norm():
	super()
	if not get_tree().paused:
		return
	is_show = true
	is_idle = true
	if is_instance_valid(anim_tree):
		## DISABLED：引擎不再自动推进它。之前设 ALWAYS 再等 0.05 秒才冻回去，
		## 那 0.05 秒里 idle 动画真的走了几帧 → 就是"种下瞬间明显长大一点点"。
		anim_tree.process_mode = Node.PROCESS_MODE_DISABLED
		var playback: AnimationNodeStateMachinePlayback = anim_tree.get("parameters/AnimationNodeStateMachine/playback")
		if playback:
			## 直接进 idle：explode 没有回 idle 的边，走 Start 反而更绕
			playback.start(&"CherryBomb_idle")
		## 手动推进一个极小的固定量（8ms，占 0.4 秒周期 2%）：
		## 目的是让 track 真的把 idle 首帧 blend + apply 到各个 Sprite2D 上；
		## 推 0 秒部分情况下不落值，画面会退回场景存的 explode 起手姿态（"种下就胀大"）。
		## 之后 process_mode 一直是 DISABLED，所以时间就停在这一点，完全静止。
		anim_tree.advance(0.008)
	_pending_explode = true
	set_process(true)


## 植物本体是 PAUSABLE，暂停期间这里不会被执行 → 解除暂停后的第一帧才放开爆炸
func _process(_delta: float) -> void:
	if not _pending_explode:
		return
	_pending_explode = false
	set_process(false)
	if is_instance_valid(anim_tree):
		anim_tree.process_mode = Node.PROCESS_MODE_PAUSABLE
		## ⚠️ 不能只靠 is_idle = false 让状态机自己从 idle 走过去：
		## idle→explode 那条过渡是 advance_mode = At End(2)，而 CherryBomb_idle 是
		## 0.4 秒的循环动画 —— 它永远到不了"结尾"，于是永远卡在 idle 里放大缩小，炸不了。
		## 这里直接 start 到爆炸状态，效果与正常种下（Start → explode）完全一致。
		var playback: AnimationNodeStateMachinePlayback = anim_tree.get("parameters/AnimationNodeStateMachine/playback")
		if playback:
			playback.start(&"CherryBomb_explode")
	is_show = false
	is_idle = false


## 被压扁时不显示压扁贴图，直接死亡爆炸
func be_flattened():
	if is_ultimate_invincible:
		return
	character_death_disappear()

func be_flattened_from_enemy(_character: Character000Base):
	if is_ultimate_invincible:
		return
	character_death_disappear()

## 亡语
func death_language():
	bomb_component.judge_death_bomb()
