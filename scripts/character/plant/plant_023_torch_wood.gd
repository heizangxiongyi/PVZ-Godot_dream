extends Plant000Base
class_name Plant023TorchWood

## 当前升级的子弹
var curr_bullet_up :Array[Bullet000Base] = []
## 子弹根节点
var bullets:Node2D
var upgrade_speed_multiplier := 1.0

## 子弹升级数据
const bullet_upgrade_data = {
	Global.BulletType.Bullet001Pea: Global.BulletType.Bullet006PeaFire,
	Global.BulletType.Bullet002PeaSnow: Global.BulletType.Bullet001Pea,
}

func ready_norm() -> void:
	super()
	var main_game:MainGameManager = get_tree().current_scene
	bullets = main_game.bullets

## 子弹进入升级区域
func _on_area_2d_up_bullet_area_entered(area: Area2D) -> void:
	var bullet:Bullet000Base = area.owner
	if is_instance_valid(bullet) and bullet.is_can_up and bullet.bullet_type in bullet_upgrade_data:
		_up_bullet.call_deferred(bullet)

## 子弹离开当前区域
func _on_area_2d_up_bullet_area_exited(area: Area2D) -> void:
	var bullet:Bullet000Base = area.owner
	if bullet in curr_bullet_up:
		curr_bullet_up.erase(bullet)

## 升级子弹
func _up_bullet(curr_bullet:Bullet000Base):
	if is_instance_valid(curr_bullet) and not curr_bullet.is_queued_for_deletion() and curr_bullet not in curr_bullet_up:
		var new_bullet_up_scenes = Global.get_bullet_scenes(bullet_upgrade_data[curr_bullet.bullet_type])
		var bullet_up :Bullet000Base = new_bullet_up_scenes.instantiate()
		bullet_up.init_bullet(curr_bullet.get_bullet_paras())
		bullet_up.speed *= upgrade_speed_multiplier
		## 升级后的子弹继承原子弹的伤害来源（关卡结束的伤害统计）
		bullet_up.damage_source = curr_bullet.damage_source
		# 冰豌豆连续经过两座火炬时，保留第一次强化前的基础份额。
		var base_share := curr_bullet.damage_boost.base_fraction if curr_bullet.damage_boost != null else 1.0
		bullet_up.damage_boost = Bullet000Base.DamageBoost.new(Global.make_plant_damage_source(plant_type), base_share / 2.0)
		if bullet_up is BulletLinear000Base and curr_bullet is BulletLinear000Base:
			bullet_up.copy_storm_flight(curr_bullet)
		curr_bullet_up.append(bullet_up)
		bullets.add_child(bullet_up)
		## 继承原子弹的大小和伤害（大豆过火炬变大火球）
		bullet_up.body.scale = curr_bullet.body.scale
		bullet_up.attack_value = curr_bullet.attack_value * 2
		curr_bullet.queue_free()
