extends Plant000Base
class_name Plant028Blover

## 三叶草吹的时间
@export var blover_time:float = 2.0

## 第一次吹散是否已经触发（由动画 `Blover_blow.tres` 的 method track 在 0.833s 调用 `blow_away_fog()`）。
## 置 true 之后**只有空中僵尸**转成持续生效，一直到 `blover_time` 到点死亡为止。
var is_blow_away_once:=false

func ready_norm():
	super()
	## 三叶草存在期间无敌，不被僵尸吃掉
	is_ultimate_invincible = true
	## 手动计时，暂停时不计入时间，避免菜单暂停时三叶草提前消失
	var elapsed: float = 0.0
	while elapsed < blover_time:
		if not get_tree().paused:
			elapsed += get_process_delta_time()
			## 0.833s 首次触发之后，空中僵尸转成**持续生效**：
			## 这段时间里才飘过来的气球也会被吹走。
			## ⚠️ 元素扩散不在这里，它保持「0.833s 只扩散一次」（见 blow_away_fog）。
			if is_blow_away_once:
				_continuous_blow()
		await get_tree().process_frame
	is_ultimate_invincible = false
	hp_component.Hp_loss_death()

## 吹散迷雾（由动画 method track 触发，**只跑一次**）
## 一次性那部分：迷雾飘散、风环风线特效、水/火元素扩散。
## 重复触发会叠加 Tween / 重建风环，所以必须守住 is_blow_away_once。
func blow_away_fog():
	if is_blow_away_once:
		return
	is_blow_away_once = true
	if is_instance_valid(Global.main_game.background_manager.fog):
		Global.main_game.background_manager.fog.be_flow_away()

	## 这一次 push 顺带触发 MainGameManager 的风线 / 风环特效（只此一次）
	EventBus.push_event("blover_blow_away_in_sky_zombie", global_position)
	## 扩散水/火元素附着：只扩散这一次（按 0.833s 那一刻的快照）
	EventBus.push_event("blover_spread_element_attachment")

## 铲子可以铲掉三叶草（手套仍然搬不动，见 hm_item._is_blover_plant）。
## 🔴 必须先解无敌：`Plant000Base.character_death()` 开头就是
## `if is_ultimate_invincible: return`。不解锁的话 Hp_loss 已经把
## `hp_component.is_death` 置成 true、死亡却被拦下，之后计时到点再调
## `Hp_loss_death()` 也不会再发死亡信号（setter 里 `not is_death` 挡住了），
## 结果就是三叶草以 0 血永久钉在场上 —— 比卡退更难查。
func be_shovel_kill():
	if is_locked_by_imitater:
		return
	is_ultimate_invincible = false
	## 铲掉的那一刻风环/风线一起收掉（视觉口径 2026-11-02 22:05）。
	## 只挂在铲除上：自然到期（2.0s 判死）要保留风环最后 1 秒的渐隐。
	var game: MainGameManager = Global.main_game
	if is_instance_valid(game):
		game.stop_blover_wind_effect(global_position)
	super()

## 持续生效部分：只负责吹空中僵尸（0.833s 之后每帧都跑）
## ⚠️ 刻意**不走** EventBus 的 `blover_blow_away_in_sky_zombie`：
## 那个事件同时挂着 MainGameManager 的风环监听，每帧 push 会把风环反复重建
## （`_spawn_wind_ring` 每次都先 queue_free 旧的再新建，风环会永远停在旋转角 0），
## 所以这里直接调 zombie_manager。吹走本身是幂等的（见僵尸的 is_blown_away_by_blover）。
func _continuous_blow() -> void:
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game):
		return
	game.zombie_manager.blover_blow_away_in_sky_zombie(global_position)
