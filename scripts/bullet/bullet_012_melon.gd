extends Bullet000ParabolaBase
class_name Bullet012Melon


@onready var spatter_component: SpatterComponent = $SpatterComponent

## 攻击一次
func attack_once(enemy:Character000Base):
	if targets_ground:
		# Overlap lists still describe the previous physics tick, before landing.
		var direct := _landing_areas(area_2d_attack)
		for area in direct:
			var target := area.owner as Zombie000Base
			if target.curr_be_attack_status & can_attack_zombie_status:
				enemy = target
				break
	super(enemy)
	## 溅射在 super() 之后才结算，那时基类 push/pop 已退出，不自己标来源会记成「其他」
	var prev_source := Global.push_damage_source(damage_source)
	if targets_ground:
		var splash := _landing_areas(spatter_component.area_2d_spatter, spatter_component.spatter_lane_up_down)
		spatter_component.spatter_areas(splash, enemy, lane, umbrella_damage_multiplier)
	else:
		spatter_component.spatter_all_area_zombie(enemy, lane, umbrella_damage_multiplier)
	Global.pop_damage_source(prev_source)


func _landing_areas(area: Area2D, lane_radius: int = 0) -> Array[Area2D]:
	var shape := area.get_node("CollisionShape2D") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape.shape
	query.transform = shape.global_transform
	query.collision_mask = area.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hits: Array[Area2D] = []
	for result in get_world_2d().direct_space_state.intersect_shape(query):
		var hit := result.collider as Area2D
		var zombie := hit.owner as Zombie000Base
		if not zombie or zombie.is_death or hit.is_in_group("debug_blue_rect"):
			continue
		# Direct hits stay in the landing lane. Splash uses the configured row range.
		if lane_radius < 0 or absi(zombie.lane - lane) <= lane_radius:
			hits.append(hit)
	return hits
