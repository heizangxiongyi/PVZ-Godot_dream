extends SwimBoxComponent
class_name SwimBoxComponentNorm
## 普通僵尸游泳组件

const SWIM_BODY_OFFSET_Y := 30.0

## 身体在陆地状态下的固定局部高度。
var _body_land_y := 0.0
## 当前实际重叠的泳池检测区。螺旋跨过相邻水区时可能同时重叠多个区域，
## 只有从 0→1 或 1→0 时才真正切换水陆状态。
var _overlapping_pools: Dictionary[int, Area2D] = {}
var _visual_in_pool := false
var _body_tween: Tween = null


func _ready() -> void:
	_body_land_y = body.position.y
	_visual_in_pool = owner.is_swimming


func _set_realtime_row_type(in_pool: bool) -> void:
	var zombie := owner as Zombie000Base
	if not is_instance_valid(zombie):
		return
	zombie.update_zombie_row_type_realtime(
		Global.ZombieRowType.Pool if in_pool else Global.ZombieRowType.Land
	)


func _stop_body_tween() -> void:
	if _body_tween != null and _body_tween.is_valid():
		_body_tween.kill()
	_body_tween = null


## 实际进入泳池：立即切换水中外观，再播放下沉动画。
func _on_area_2d_area_entered(area: Area2D) -> void:
	if not area.owner is Pool:
		return
	if owner_is_death:
		return
	var pool_id := area.get_instance_id()
	if _overlapping_pools.has(pool_id):
		return
	_overlapping_pools[pool_id] = area
	if _visual_in_pool:
		return
	var zombie := owner as Zombie000Base
	if is_instance_valid(zombie) and zombie.should_drown_on_vortex_water_entry():
		return

	_visual_in_pool = true
	_set_realtime_row_type(true)
	if body_change_swim:
		for sprite_path in body_change_swim.sprite_disappear:
			get_node(sprite_path).visible = false
		for sprite_path in body_change_swim.sprite_appear:
			get_node(sprite_path).visible = true

	appear_splash()
	_stop_body_tween()
	if not owner.is_seaweed:
		_body_tween = create_tween()
		_body_tween.tween_property(body, "position:y", _body_land_y + SWIM_BODY_OFFSET_Y, 0.5)
		await _body_tween.finished
		_body_tween = null
		if _visual_in_pool:
			signal_change_is_swimming.emit(true)
	else:
		body.position.y = _body_land_y + SWIM_BODY_OFFSET_Y
		body.zombie_body_up_from_pool()
		signal_change_is_swimming.emit(true)


## 实际离开最后一个泳池区域：立即切换陆地外观并恢复固定身体高度。
func _on_area_2d_area_exited(area: Area2D) -> void:
	if not area.owner is Pool:
		return
	_overlapping_pools.erase(area.get_instance_id())
	if not _overlapping_pools.is_empty() or not _visual_in_pool:
		return
	if owner_is_death:
		return

	_visual_in_pool = false
	_set_realtime_row_type(false)
	appear_splash()
	if body_change_swim:
		for sprite_path in body_change_swim.sprite_disappear:
			get_node(sprite_path).visible = true
		for sprite_path in body_change_swim.sprite_appear:
			get_node(sprite_path).visible = false

	_stop_body_tween()
	_body_tween = create_tween()
	_body_tween.tween_property(body, "position:y", _body_land_y, 0.5)
	signal_change_is_swimming.emit(false)
