extends SceneTree


func _initialize() -> void:
	var plant: Plant000Base = load("res://scenes/character/plant/plant_020_tanglekelp.tscn").instantiate()
	plant.init_plant({
		Plant000Base.E_PInitAttr.CharacterInitType: Character000Base.E_CharacterInitType.IsShow,
	})
	root.add_child(plant)
	await process_frame
	print("TANGLEKELP_NO_CELL_TEST_OK")
	quit()
