extends Node2D

signal plant_changed(plant: Plant000Base)

const CHERRY := preload("res://scenes/character/plant/plant_003_cherry_bomb.tscn")
const REGROW_SECONDS := 10.0
@export var debug_show_both_bars := true
const PLANT_OFFSET := Vector2(0, -29)

@onready var sprout: Plant1000Sprout = $Sprout
@onready var bar: ProgressBar = $Regrowth
@onready var health_bar: ProgressBar = $Health

var cherry: Plant003CherryBomb
var active_plant: Plant000Base
var primed := false
var elapsed := 0.0
var row := -1:
	set(value):
		row = value
		if is_instance_valid(cherry):
			cherry.lane = row


func _ready() -> void:
	bar.max_value = REGROW_SECONDS
	_grow_cherry()


func _grow_cherry() -> void:
	set_process(false)
	bar.visible = debug_show_both_bars
	if debug_show_both_bars:
		bar.value = REGROW_SECONDS
	sprout.hide()
	primed = false
	cherry = CHERRY.instantiate() as Plant003CherryBomb
	cherry.character_init_type = Character000Base.E_CharacterInitType.IsShow
	cherry.lane = row
	cherry.position = PLANT_OFFSET
	add_child(cherry)
	health_bar.visible = debug_show_both_bars
	health_bar.max_value = cherry.hp_component.max_hp
	health_bar.value = cherry.hp_component.curr_hp
	# 展示状态保持待机，手动引爆和被啃死共用原版爆炸组件。
	cherry.hp_component.signal_hp_component_death.connect(cherry.bomb_component.bomb_once, CONNECT_ONE_SHOT)
	cherry.bomb_component.signal_bomb_once.connect(_begin_regrowth, CONNECT_ONE_SHOT)
	active_plant = cherry
	plant_changed.emit(active_plant)


func detonate() -> void:
	if primed or not is_instance_valid(cherry):
		return
	primed = true
	cherry.is_show = false
	cherry.is_idle = false
	var playback := cherry.anim_tree.get("parameters/AnimationNodeStateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(&"CherryBomb_explode")


func _begin_regrowth() -> void:
	# 爆炸特效留在爆点，花盆与新苗可继续移动。
	var effect := cherry.get_node("BombComponent/BombEffect") as Node2D
	effect.reparent(get_parent())
	effect.z_index = 100
	cherry.hide()
	cherry.queue_free()
	cherry = null
	health_bar.hide()
	sprout.show()
	active_plant = sprout
	plant_changed.emit(active_plant)
	elapsed = 0.0
	bar.value = 0.0
	bar.show()
	set_process(true)


func _process(delta: float) -> void:
	if is_instance_valid(cherry):
		return
	elapsed = minf(elapsed + delta, REGROW_SECONDS)
	bar.value = elapsed
	if elapsed >= REGROW_SECONDS:
		_grow_cherry()


func update_bites(zombies: Array[Zombie000Base]) -> void:
	var being_eaten := false
	for zombie in zombies:
		if _update_bite(zombie):
			being_eaten = true
	if is_instance_valid(cherry):
		var hp := cherry.hp_component
		health_bar.value = hp.curr_hp
		health_bar.visible = debug_show_both_bars or being_eaten or hp.curr_hp < hp.max_hp


# 探路场景没有普通关卡的 PlantCell。只手动分配啃咬目标，沿用原攻击组件的扣血和音效。
func _update_bite(zombie: Zombie000Base) -> bool:
	if zombie.is_death or zombie.is_queued_for_deletion():
		return false
	var attack := zombie.attack_component as AttackComponentZombieNorm
	if not attack:
		return false
	var eating := false
	if is_instance_valid(cherry) and not primed and zombie.lane == row and not zombie.is_hypno:
		var mouth := attack.get_node("DetectComponent/Area2d/CollisionShape2D") as CollisionShape2D
		var plant := cherry.get_node("HurtBoxComponent/HurtBoxDetection/CollisionShape2D") as CollisionShape2D
		eating = mouth.shape.collide(mouth.global_transform, plant.shape, plant.global_transform)
	if zombie.is_attack == eating:
		return eating
	attack.detect_component.enemy_can_be_attacked = cherry if eating else null
	attack.update_is_attack_factors(eating, AttackComponentBase.E_IsAttackFactors.RayEnemy)
	zombie.is_attack = eating
	zombie.is_idle = not eating
	var state := &"eat" if eating else &"Idle"
	if zombie.zombie_type == Global.ZombieType.Z008Football:
		state = &"Zombie_football_eat" if eating else &"Zombie_football_idle"
	var playback := zombie.get_node("AnimationTree").get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	playback.start(state)
	return eating

