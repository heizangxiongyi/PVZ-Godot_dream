extends Plant000Base
class_name Plant028Blover

## 三叶草吹的时间
@export var blover_time:float = 2.0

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
		await get_tree().process_frame
	is_ultimate_invincible = false
	hp_component.Hp_loss_death()

## 吹散迷雾
func blow_away_fog():
	if is_blow_away_once:
		return
	is_blow_away_once = true
	if is_instance_valid(Global.main_game.background_manager.fog):
		Global.main_game.background_manager.fog.be_flow_away()

	EventBus.push_event("blover_blow_away_in_sky_zombie", global_position)
	## 同时扩散水/火元素附着
	EventBus.push_event("blover_spread_element_attachment")
