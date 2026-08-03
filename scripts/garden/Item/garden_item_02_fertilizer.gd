extends ItemPlantNeedBase
class_name Fertilizer

func play_plant_need_item_sfx():
	await get_tree().create_timer(0.2).timeout
	var sfx = SoundManager.SFXOtherMap[sfx_string_name]
	var player = SoundManager.play_sfx_with_pool(sfx)
	if player:
		player.volume_db = 12.0
