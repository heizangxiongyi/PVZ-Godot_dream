extends Plant000Base
class_name Plant002SunFlower

@onready var create_sun_component: CreateSunComponent = $CreateSunComponent


func ready_norm() -> void:
	super()
	if is_zombie_mode:
		create_sun_component.disable_component(ComponentNormBase.E_IsEnableFactor.GameMode)

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(create_sun_component.owner_update_speed)


## 被僵尸啃食一次特殊效果,魅惑\大蒜\我是僵尸生产阳光
func _be_zombie_eat_once_special(_attack_zombie:Zombie000Base):
	if is_zombie_mode:
		create_sun_component._on_be_eat_once()

## 植物死亡
func character_death():
	if is_zombie_mode:
		create_sun_component._on_character_death()
	super()

## 施肥大招：发光动画→产出大阳光→恢复，共1秒
func has_ultimate() -> bool:
	return true

func _on_fertilizer_ultimate() -> void:
	var create_sun_comp = create_sun_component
	var body_ref = body
	var marker = create_sun_comp.marker_2d_create_sun
	var tween = create_tween()
	tween.tween_method(func(val): body_ref.set_other_color(BodyCharacter.E_ChangeColors.CreateSunColor, val), Color(1, 1, 1), Color(2, 2, 2), 0.5)
	tween.tween_callback(func(): _spawn_big_sun(marker))
	tween.tween_method(func(val): body_ref.set_other_color(BodyCharacter.E_ChangeColors.CreateSunColor, val), Color(2, 2, 2), Color(1, 1, 1), 0.5)
	await get_tree().create_timer(1.0).timeout
	_end_ultimate()

## 产出一枚二倍大、面额300的阳光
func _spawn_big_sun(marker:Marker2D) -> void:
	SoundManager.play_character_SFX(&"Throw1")
	var new_sun:Sun = SceneRegistry.SUN.instantiate()
	new_sun.init_sun(300, Global.main_game.suns.to_local(marker.global_position))
	Global.main_game.suns.add_child(new_sun)
	new_sun.call_deferred("set", "scale", Vector2(2, 2))
	var tween = new_sun.create_tween()
	tween.tween_property(new_sun, "position:y", -15, 0.3).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(new_sun, "position:y", 45, 0.6).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	new_sun.spawn_sun_tween = get_tree().create_tween()
	new_sun.spawn_sun_tween.set_parallel()
	new_sun.spawn_sun_tween.tween_subtween(tween)
	new_sun.spawn_sun_tween.tween_property(new_sun, "position:x", randf_range(-30, 30), 0.9).as_relative()
	new_sun.spawn_sun_tween.finished.connect(new_sun.on_sun_tween_finished)
