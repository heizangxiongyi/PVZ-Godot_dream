extends Plant048CobCannon

const SHELL := preload("res://scenes/bullet/bullet_016_cob_cannon.tscn")
var blast_size: Vector2
var _rate := 1.0
@onready var _reload_clip: Animation = $AnimationPlayer.get_animation(&"CobCannon_charge")
@onready var _playback: AnimationNodeStateMachinePlayback = $AnimationTree.get("parameters/StateMachine/playback")


func configure_lawn(size: Vector2, rate: float) -> void:
	blast_size = size
	_rate = rate
	$AnimationTree.set("parameters/TimeScale/scale", rate)
	charge_cd_timer.wait_time = charge_cd


func reload_fraction() -> float:
	if is_bullet:
		return 1.0
	var elapsed := charge_cd - charge_cd_timer.time_left
	if _playback.get_current_node() == &"CobCannon_charge":
		elapsed += _playback.get_current_play_position() / _rate
	return minf(elapsed / (charge_cd + _reload_clip.length / _rate), 0.999)


func ready_show():
	super()
	# 探路没有种植格，保留普通关卡的攻击和装填状态机。
	charge_cd_timer = Timer.new()
	charge_cd_timer.one_shot = true
	add_child(charge_cd_timer)
	charge_cd_timer.timeout.connect(_on_charge_cd_timer_timeout)


# 发射动画在炮弹离膛时调用。落点在左键按下时已锁定。
func shoot_bullet():
	is_attack = false
	var shell := SHELL.instantiate() as Bullet016CobCannon
	shell.flight_rate = _rate
	shell.init_cannon(attack_target_global_pos, Global.make_plant_damage_source(plant_type))
	var bounds := RectangleShape2D.new()
	bounds.size = blast_size
	var collider := shell.get_node("BombComponent/Area2DBomb/CollisionShape2D") as CollisionShape2D
	collider.shape = bounds
	var lawn := get_parent() as Node2D
	shell.position = lawn.to_local(marker_2d_bullet.global_position)
	lawn.add_child(shell)
	# 普通关卡由特效层接管爆炸，探路要让特效在炮弹销毁后继续播放。
	var effect := shell.bomb_component.bomb_effect
	shell.bomb_component.signal_bomb_once.connect(func():
		effect.reparent(lawn)
		effect.z_index = 100
	, CONNECT_ONE_SHOT)
	SoundManager.play_character_SFX("coblaunch")
