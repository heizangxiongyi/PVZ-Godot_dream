extends Node2D
class_name SpatterComponent
## 子弹溅射伤害组件

@onready var area_2d_spatter: Area2D = $Area2DSpatter

## 总溅射伤害
@export var sum_attack_value:int=40
## 溅射伤害范围
@export var range_attack_value:Vector2i=Vector2i(1, 13)
## 溅射到的上下行,默认为-1,无关行属性
@export var spatter_lane_up_down := -1
@export_group("攻击相关")
## 伤害类型（Global.AttackMode：0=Norm 先扣防具，1=Penetration 穿门打本体）
## 默认 Penetration 保持西瓜等原有行为；火豌豆在场景里改成 0
@export_enum("Norm", "Penetration", "Real") var attack_mode:int = 1
## 可以攻击的敌人状态
## 伤害元素：只决定飘字颜色（火豌豆/火瓜=Fire，冰瓜=Ice，西瓜=Normal）
@export var damage_element: Global.E_DamageElement = Global.E_DamageElement.Normal
@export_flags("1 正常", "2 悬浮", "4 地刺", "8 低矮") var can_attack_plant_status:int = 9
@export_flags("1 正常", "2 跳跃", "4 水下", "8 空中", "16 地下") var can_attack_zombie_status:int = 1

## 溅射伤害
func spatter_all_area_zombie(direct_hit_enemy:Character000Base, lane:int=-1, damage_multiplier: int = 1):
	spatter_areas(area_2d_spatter.get_overlapping_areas(), direct_hit_enemy, lane, damage_multiplier)


func _splash_targets(areas: Array[Area2D], direct_hit_enemy: Character000Base) -> Array[Character000Base]:
	var all_splatter_enemy:Array[Character000Base] = []
	for area in areas:
		var enemy:Character000Base = area.owner
		if direct_hit_enemy == enemy:
			continue
		## 已死亡的角色不再被溅射（尸体还在场上时跳过）
		if enemy.is_death:
			continue
		## 如果不是可攻击状态敌人 植物
		if enemy is Plant000Base and not enemy.curr_be_attack_status & can_attack_plant_status:
			continue

		if enemy is Zombie000Base and not enemy.curr_be_attack_status & can_attack_zombie_status:
			continue

		## 同一个僵尸可能有多个 Area2D（身体+手持防具），去重防止溅射两次
		if not all_splatter_enemy.has(enemy):
			all_splatter_enemy.append(enemy)
	return all_splatter_enemy


func _damage_share(count: int, multiplier: int) -> int:
	return clampi(int(float(sum_attack_value) / count), range_attack_value.x, range_attack_value.y) * multiplier


func spatter_areas(areas: Array[Area2D], direct_hit_enemy: Character000Base, lane: int, damage_multiplier: int):
	var targets := _splash_targets(areas, direct_hit_enemy)
	if targets.is_empty():
		return
	var damage := _damage_share(targets.size(), damage_multiplier)
	for enemy in targets:
		if enemy is ZB000Base or spatter_lane_up_down == -1 or lane == -1 or absi(enemy.lane - lane) <= spatter_lane_up_down:
			attack_enemy(enemy, damage)


# 只读取预计碰撞点的溅射覆盖和分摊，不触发实际扣血、减速或灼烧。
func predicted_splash_damage(space: PhysicsDirectSpaceState2D, impact: Vector2, direct: Zombie000Base,
		front: Zombie000Base, multiplier: int, ground: bool) -> int:
	var area := $Area2DSpatter as Area2D
	var collider := $Area2DSpatter/CollisionShape2D as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	query.transform = Transform2D(0.0, impact) * transform * area.transform * collider.transform
	query.collision_mask = area.collision_mask
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var areas: Array[Area2D] = []
	# 草坪探路在分摊前按行筛选，普通关卡在分摊后筛选。
	for result in space.intersect_shape(query, 256):
		var hit := result.collider as Area2D
		var enemy := hit.owner as Character000Base
		if not enemy or hit.name == &"DebugArea" or hit.is_in_group("debug_blue_rect"):
			continue
		if ground:
			if not enemy is Zombie000Base or enemy.is_hypno or enemy.is_queued_for_deletion():
				continue
			if spatter_lane_up_down >= 0 and absi(enemy.lane - direct.lane) > spatter_lane_up_down:
				continue
		areas.append(hit)
	var targets := _splash_targets(areas, direct)
	return _damage_share(targets.size(), multiplier) if targets.has(front) else 0

func attack_enemy(enemy:Character000Base, damage_per_enemy:int):
	enemy.be_attacked_bullet(damage_per_enemy, attack_mode, true, false, damage_element)
