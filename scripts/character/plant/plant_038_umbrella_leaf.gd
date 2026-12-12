extends Plant000Base
class_name Plant038UmbrellaLeaf

@onready var projectile_contact: Marker2D = $ProjectileContact
@export var is_activate_umbrella:=false
@onready var _head_shape: CollisionShape2D = $HurtBoxComponent/HurtBoxReal/CollisionShape2D


func projectile_head_position() -> Vector2:
	var top := _head_shape.to_global(Vector2(0, _head_shape.shape.get_rect().position.y))
	top.y = minf(top.y, projectile_contact.global_position.y)
	return top

func _on_area_2d_umbrella_area_entered(area: Area2D) -> void:
	var area_owner = area.owner
	## 如果是蹦极僵尸
	if area_owner is Zombie021Bungi:
		is_activate_umbrella = true
		area_owner.be_umbrella_leaf()

func activete_umbrella():
	z_index = 101
	is_activate_umbrella = true

## 激活保护伞一次,动画调用
func activate_umbrella_once():
	is_activate_umbrella = false
	z_index = 0


