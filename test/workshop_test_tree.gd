extends SceneTree
## 仅在独立测试进程内停止主游戏的定时存档，避免调试断言中断后误写主游戏数据。
var save_timer_stopped := false


func _init() -> void:
	process_frame.connect(_disable_global_autosave,CONNECT_ONE_SHOT)


func _disable_global_autosave() -> void:
	var game := root.get_node_or_null("Global")
	if game == null:
		return
	var save_callback := Callable(game,"_on_save_game_timer_timeout")
	for node in game.get_children():
		if node is Timer and node.timeout.is_connected(save_callback):
			node.stop()
			save_timer_stopped = node.is_stopped()
	if not save_timer_stopped:
		push_error("未能隔离主游戏存档，停止测试")
		quit(1)
		return
	print("WORKSHOP_AUTOSAVE_OFF")


func _stop_test_sounds() -> void:
	# fixed-fps 模式下几秒游戏时间只经过数毫秒，给 Dummy 音频线程留出回收时间。
	var players: Array = root.get_node("SoundManager").sfx_bullet_pool
	for audio: AudioStreamPlayer in players:
		audio.stop()
		audio.stream = null
	if not players.is_empty():
		OS.delay_msec(85)
		await process_frame
