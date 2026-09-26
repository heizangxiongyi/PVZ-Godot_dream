extends ItemPlantNeedBase
class_name Phonograph

static var active_count := 0
static var current_player: AudioStreamPlayer = null


func use_it():
	var clone_item_plant_cell = curr_plant_cell
	var clone: ItemBase = clone_self()
	clone.global_position = clone_item_plant_cell.global_position + correct_position

	deactivate_it(false)
	clone.visible = true

	clone.anim_lib.get_animation("ALL_ANIMS").loop_mode = Animation.LOOP_LINEAR
	clone.anim_lib.play("ALL_ANIMS")

	if Phonograph.current_player and Phonograph.current_player.playing:
		Phonograph.current_player.stop()

	Phonograph.active_count += 1
	SoundManager.bgm_play.stream_paused = true

	var sfx = SoundManager.SFXOtherMap[&"phonograph"]
	Phonograph.current_player = SoundManager.play_sfx_with_pool(sfx)
	if Phonograph.current_player:
		Phonograph.current_player.volume_db = 6.0

	var music_length = sfx.get_length()
	await get_tree().create_timer(music_length).timeout

	Phonograph.active_count -= 1
	if Phonograph.active_count <= 0:
		SoundManager.bgm_play.stream_paused = false

	if clone_item_plant_cell and is_instance_valid(clone_item_plant_cell):
		clone_item_plant_cell.use_item_in_this(self)

	clone.queue_free()
