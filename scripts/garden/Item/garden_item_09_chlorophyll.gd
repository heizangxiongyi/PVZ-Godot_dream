extends ItemPlantNeedBase
class_name Chlorophyll

## 叶绿素道具（纯装饰，播放逐帧动画，无实际效果）

func use_it():
	var clone_item_plant_cell = curr_plant_cell
	var clone: ItemBase = clone_self()

	if clone_item_plant_cell and correct_position:
		clone.global_position = clone_item_plant_cell.global_position + correct_position

	deactivate_it(false)
	clone.visible = true
	clone.anim_lib.play("ALL_ANIMS")

	await clone.anim_lib.animation_finished

	clone.queue_free()
