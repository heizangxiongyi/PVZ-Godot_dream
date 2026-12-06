extends Plant000Base
class_name Plant999Imitater

## 模仿的植物类型
var imitater_plant_type :Global.PlantType = Global.PlantType.Null
@onready var imitater_effect: Node2D = $ImitaterEffect
## 被锁定的前置植物（变身完成自动解锁）
var locked_pre_plant: Plant000Base = null


func _ready():
	## 模仿者的本体和变身动画必须服从场景树暂停。
	## 基类会把 Body 设为 ALWAYS，若不覆盖，暂停时模仿者仍会继续动。
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if is_instance_valid(body):
		body.process_mode = Node.PROCESS_MODE_PAUSABLE
	var animation_player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if is_instance_valid(animation_player):
		animation_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	var animation_tree := get_node_or_null("AnimationTree") as AnimationTree
	if is_instance_valid(animation_tree):
		animation_tree.process_mode = Node.PROCESS_MODE_PAUSABLE
	if is_instance_valid(imitater_effect):
		imitater_effect.process_mode = Node.PROCESS_MODE_PAUSABLE
		for particle in imitater_effect.find_children("*", "GPUParticles2D", true, false):
			particle.process_mode = Node.PROCESS_MODE_PAUSABLE
	await get_tree().process_frame
	if plant_cell and is_instance_valid(plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]):
		var down_type = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down].plant_type
		if down_type == Global.PlantType.P063WaterBasin:
			position.y -= 12
		elif down_type == Global.PlantType.P034FlowerPot:
			position.y -= 6

func _exit_tree():
	if is_instance_valid(locked_pre_plant):
		locked_pre_plant.is_locked_by_imitater = false
		locked_pre_plant = null


func update_imitater():
	## plant_cell创造植物,该函数会先等待一帧,当前模仿者死亡后创建
	plant_cell.imitater_create_plant(imitater_plant_type)
	imitater_effect.visible = true
	imitater_effect.z_index += 1
	imitater_effect.activate_it()
	## 角色死亡直接消失
	character_death_disappear()
