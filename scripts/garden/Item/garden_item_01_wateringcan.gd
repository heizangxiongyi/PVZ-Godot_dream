extends ItemPlantNeedBase
class_name WateringCan

@onready var zen_gold_tool_reticle_result: Sprite2D = $ZenGoldToolReticleResult
var curr_plant_cells:Array[PlantCellGarden]


func judge_is_curr_plant_cell() -> bool:
	return curr_plant_cells != []


func use_it():
	var clone_item_plant_cells = curr_plant_cells.duplicate(true)
	var clone:ItemBase = clone_self()

	if clone_item_plant_cells.size() == 1 and correct_position:
		clone.global_position = clone_item_plant_cells[0].global_position + correct_position

	deactivate_it(false)
	clone.visible = true
	clone.anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_LINEAR
	clone.anim_lib.play("ALL_ANIMS")

	await get_tree().create_timer(0.2).timeout
	var sfx = SoundManager.SFXOtherMap[sfx_string_name]
	var player = SoundManager.play_sfx_with_pool(sfx)
	if player:
		player.volume_db = 25.0

	await get_tree().create_timer(1.4).timeout
	if player:
		player.stop()

	for plant_cell in clone_item_plant_cells:
		if plant_cell and is_instance_valid(plant_cell):
			plant_cell.use_item_in_this(self)
	clone.queue_free()


func clone_self():
	var clone = super.clone_self()
	clone.zen_gold_tool_reticle_result.visible = false
	return clone


func _on_area_2d_area_entered(area: Area2D) -> void:
	var new_plant_cell:PlantCellGarden = area.get_parent()
	curr_plant_cells.append(new_plant_cell)
	new_plant_cell.plant_cell_light()


func _on_area_2d_area_exited(area: Area2D) -> void:
	var new_plant_cell:PlantCellGarden = area.get_parent()
	curr_plant_cells.erase(new_plant_cell)
	new_plant_cell.plant_cell_color_restore()
