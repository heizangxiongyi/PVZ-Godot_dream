extends BulletLinear000Base

# 同一帧内身体和防具的信号顺序不固定，只允许同一个目标的防具拦下尖刺。
var _body_target: Zombie000Base


func _on_area_2d_attack_area_entered(area: Area2D) -> void:
	if is_queued_for_deletion():
		return
	var zombie := area.owner as Zombie000Base
	if _body_target != null and zombie != _body_target:
		return
	if zombie == null:
		super(area)
		return
	if zombie.is_death or not (zombie.curr_be_attack_status & can_attack_zombie_status):
		return
	var hp := zombie.hp_component as HpComponentZombie
	if area.name == &"DebugArea" or area.is_in_group(&"debug_blue_rect"):
		# 防具破损后，隐藏的检测区仍可能触发信号。
		if hp != null and hp.curr_hp_armor2 > 0:
			bullet_mode = Global.AttackMode.Norm
			attack_once(zombie)
		return
	if hp == null or hp.curr_hp_armor2 <= 0:
		super(area)
	elif _body_target == null:
		_body_target = zombie
		_resolve_body_hit.call_deferred()


func _resolve_body_hit() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_body_target) and not _body_target.is_death:
		bullet_mode = Global.AttackMode.Real
		attack_once(_body_target)
	_body_target = null
