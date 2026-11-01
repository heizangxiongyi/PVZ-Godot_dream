extends Node2D
class_name Bullet016CobCannon

@onready var bullet_shadow: Sprite2D = $BulletShadow
@onready var body: Node2D = $Body
var target_global_pos :Vector2
@onready var bomb_component: BombComponentNorm = %BombComponent
## 伤害来源（关卡结束统计面板归属）：这颗子弹不是植物本体，组件判不出 owner，
## 由发射方（plant_048_cob_cannon）在 init_cannon 时写入
var damage_source: StringName = &""

func init_cannon(curr_target_global_pos:Vector2, source:StringName = &""):
	self.target_global_pos = curr_target_global_pos
	damage_source = source
	z_index = 3999

func _ready() -> void:
	## 交给炸弹组件，bomb_once 时会 push 进伤害来源栈
	bomb_component.damage_source = damage_source
	bullet_shadow.visible = false
	var tween:Tween = get_tree().create_tween()
	tween.tween_property(body, ^"position:y", -1000, 0.8)
	await tween.finished

	await get_tree().create_timer(1, false).timeout
	global_position = target_global_pos
	bullet_shadow.visible = true
	await get_tree().create_timer(1, false).timeout
	body.rotation_degrees = 90
	tween = get_tree().create_tween()
	tween.set_parallel()
	tween.tween_property(body, ^"position:y", 0, 1)
	tween.tween_property(bullet_shadow, ^"modulate:a", 1.5, 0.8)
	tween.tween_property(bullet_shadow, ^"scale", Vector2(3.5, 3), 0.8)
	await tween.finished
	body.visible = false
	bomb_component.bomb_once()

	queue_free()
