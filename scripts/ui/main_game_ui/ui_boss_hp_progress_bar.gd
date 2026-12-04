extends Control

var maximum_hp: int

func bind_boss(boss: ZB000Base) -> void:
	maximum_hp = boss.hp_component.max_hp
	boss.hp_component.signal_hp_loss.connect(_update_health)
	_update_health(boss.hp_component.curr_hp, false)
	show()

func _update_health(hp: int, _drop: bool) -> void:
	var remaining := clampi(hp, 0, maximum_hp)
	var ratio := float(remaining) / maxi(1, maximum_hp)
	$TextureProgressBar.value = ratio * 100
	$BossIcon.position.x = lerpf(-4.0, 142.0, ratio)
	$BossNameLabel.text = "僵王博士  %d / %d" % [remaining, maximum_hp]
	$BossNameLabel.show()
