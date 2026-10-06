extends Plant000DownBase
class_name Plant017LilyPad


func _ready() -> void:
	super._ready()
	tween_up_and_down()

## 荷叶有施肥大招
func has_ultimate() -> bool:
	return true

## 施肥大招：3×3范围内的水面都种上荷叶
func _on_fertilizer_ultimate() -> void:
	var pcm = Global.main_game.plant_cell_manager
	var all_cells = pcm.all_plant_cells
	var bg_type = Global.main_game.game_para.game_BG
	var is_pool: bool = (bg_type == ResourceLevelData.GameBg.Pool) or (bg_type == ResourceLevelData.GameBg.Fog)

	## 只有泳池/迷雾关卡才有水面
	if not is_pool:
		await get_tree().create_timer(1.0).timeout
		_end_ultimate()
		return

	var center_row: int = row_col.x
	var center_col: int = row_col.y

	## 遍历3×3范围
	for r in range(center_row - 1, center_row + 2):
		for c in range(center_col - 1, center_col + 2):
			## 边界检查
			if r < 0 or r >= all_cells.size():
				continue
			if c < 0 or c >= all_cells[r].size():
				continue
			## 只有水行（第3、4行，索引2、3）才种荷叶
			if r != 2 and r != 3:
				continue
			var cell: PlantCell = all_cells[r][c]
			## create_plant内部会自动跳过已有植物的格子
			cell.create_plant(Global.PlantType.P017LilyPad)

	## 等待种植动画播放完再结束大招
	await get_tree().create_timer(1.0).timeout
	_end_ultimate()

func tween_up_and_down():
	await get_tree().physics_frame
	var tween = create_tween()
	tween.set_loops()  # 无限循环
	tween.set_trans(Tween.TRANS_SINE)  # 平滑缓动

	# 向上移动
	tween.tween_property(
		self,
		"position:y",
		position.y - 5,
		2 + randf()
	).set_ease(Tween.EASE_IN_OUT)

	# 向上移动（返回原点）
	tween.tween_property(
		self,
		"position:y",
		position.y ,
		2 + randf()
	).set_ease(Tween.EASE_IN_OUT)
