extends SwimBoxComponent
class_name SwimBoxComponentNorm
## 普通僵尸游泳组件

const SWIM_BODY_OFFSET_Y := 30.0
## 僵尸脚底根节点至少越过水域边缘这些像素后，才算真正入水。
## 这样从下方向上被吸时，不会因为帽子或身体检测框先碰到水域而提前溺亡。
const DROWN_ROOT_INSET := 0.0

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


func _process(_delta: float) -> void:
	if owner_is_death:
		return
	var zombie := owner as Zombie000Base
	if not is_instance_valid(zombie) or not zombie.should_drown_on_vortex_water_entry():
		return
	## 溺亡直接逐帧读取真实池塘碰撞箱，不再依赖游泳检测框是否先发出 entered 信号。
	for value in get_tree().get_nodes_in_group("pvz_water_collision_areas"):
		var pool_area := value as Area2D
		if _is_owner_root_inside_pool(pool_area):
			zombie.drown_from_vortex()
			return


func _is_owner_root_inside_pool(pool_area: Area2D) -> bool:
	if not is_instance_valid(pool_area):
		return false
	var owner_node := owner as Node2D
	if not is_instance_valid(owner_node):
		return false
	for child in pool_area.get_children():
		var collision := child as CollisionShape2D
		if not is_instance_valid(collision) or collision.disabled or collision.shape == null:
			continue
		if collision.shape is RectangleShape2D:
			var rect_shape := collision.shape as RectangleShape2D
			var half_size := rect_shape.size * 0.5 - Vector2.ONE * DROWN_ROOT_INSET
			if half_size.x <= 0.0 or half_size.y <= 0.0:
				continue
			var local_root := collision.to_local(owner_node.global_position)
			if absf(local_root.x) <= half_size.x and absf(local_root.y) <= half_size.y:
				return true
	return false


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
		## 可能只是帽子/身体检测框先碰到水；脚底入水前继续完成螺旋牵引。
		if _is_owner_root_inside_pool(area):
			zombie.drown_from_vortex()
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
