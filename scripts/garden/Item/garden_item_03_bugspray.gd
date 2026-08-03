extends ItemPlantNeedBase
class_name BugSpray

func use_it():
	var clone_item_plant_cell = curr_plant_cell
	var clone: ItemBase = clone_self()
	clone.global_position = clone_item_plant_cell.global_position + correct_position

	deactivate_it(false)
	clone.visible = true

	clone.anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_LINEAR
	clone.anim_lib.play("ALL_ANIMS")

	var sfx = SoundManager.SFXOtherMap[&"bugspray"]
	var player = SoundManager.play_sfx_with_pool(sfx)
	if player:
		player.volume_db = 18.0

	var music_length = sfx.get_length()
	await get_tree().create_timer(music_length).timeout

	if clone_item_plant_cell and is_instance_valid(clone_item_plant_cell):
		clone_item_plant_cell.use_item_in_this(self)

	clone.queue_free()
