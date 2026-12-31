extends "res://test/workshop_test_tree.gd"
## 用法：Godot --path . --audio-driver Dummy --script res://test/theater_test.gd
var lab
var output := ""
var temp := ""

func _initialize() -> void:
	run.call_deferred()


func mouse(point:Vector2,pressed:bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = point
	e.global_position = point
	e.pressed = pressed
	e.button_index = button
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	root.push_input(e,true)


func click(point:Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	mouse(point,true,button)
	mouse(point,false,button)


func shortcut(code:Key,shift:=false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = true
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event,true)


func has_animation(item:Dictionary) -> bool:
	for track:Array in item.tracks.values():
		if not track.is_empty():return true
	return false


func drag(a:Vector2,b:Vector2) -> void:
	mouse(a,true)
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = b
	e.global_position = b
	e.relative = b-a
	root.push_input(e,true)
	mouse(b,false)


func snap(title:String) -> void:
	if output.is_empty():return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(title+".png"))


func run() -> void:
	await process_frame
	assert(save_timer_stopped)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():output = args[0]
	temp = ProjectSettings.globalize_path("user://theater-test-%s.pstage" % Time.get_ticks_usec())
	lab = load("res://scenes/theater/studio.tscn").instantiate()
	root.add_child(lab)
	current_scene = lab
	for i in 5:await process_frame
	assert(lab.doc.layers.size()==11 and lab.selected==2)
	await snap("editor")
	var saved_flag = lab.previous_auto_quit
	assert(not auto_accept_quit)
	var first = lab.Film.sample(lab._item(),0)
	assert(first.x==200)
	var initial = lab._item().tracks.duplicate(true)
	drag(Vector2(293,255),Vector2(350,255))
	assert(is_equal_approx(lab._item().base.x,320.0))
	assert(lab._item().tracks==initial)
	assert(is_equal_approx(lab.Film.sample(lab._item(),1.75).x,550))
	lab._close_requested()
	assert(lab.confirm.visible and lab.pending=="quit")
	lab.confirm.hide()
	shortcut(KEY_Z)
	assert(lab._item().base.x==200)
	shortcut(KEY_Z,true)
	assert(is_equal_approx(lab._item().base.x,320.0))
	lab._undo()
	var before = lab._item().duplicate(true)
	drag(Vector2(323,496),Vector2(345,496))
	click(Vector2(323,496),MOUSE_BUTTON_RIGHT)
	assert(lab._item()==before and lab.time==2.0)
	# 点击“关键帧”，使用独立面板拖动位置关键帧，不动其它同时间的帧。
	click(Vector2(996,127))
	assert(lab.key_panel.visible)
	drag(Vector2(810.58,162),Vector2(817.8,162))
	assert(lab._item().tracks.position[1].t==2.0)
	assert(lab._item().tracks.rotation==initial.rotation)
	assert(lab._item().tracks.scale==initial.scale)
	lab._undo()
	lab._seek(1.25)
	lab._curve("position","in")
	assert(lab._item().tracks.position[0].curve=="in")
	assert(lab._item().tracks.rotation==initial.rotation)
	lab._animation_toggle("action")
	lab._edit("action","attack")
	lab._animation_toggle("flip")
	lab._edit("flip",true)
	lab._edit("r",12)
	lab._edit("scale",2)
	var now = lab.Film.sample(lab._item(),lab.time)
	assert(is_equal_approx(now.r,12) and now.action=="attack" and now.flip and is_equal_approx(now.sy,2))
	assert(lab._item().tracks.rotation.size()==6)
	assert(lab._item().tracks.position.size()==5)
	lab.key_panel.channel = "rotation"
	var deletion := InputEventKey.new()
	deletion.keycode = KEY_DELETE
	deletion.pressed = true
	root.push_input(deletion,true)
	assert(lab._item().tracks.rotation.size()==5 and lab._item().tracks.scale.size()==6)
	lab._details(false)
	lab._select(1)
	lab._seek(0)
	drag(Vector2(512,255),Vector2(569,255))
	assert(is_equal_approx(lab._item().base.x,520))
	lab._undo()
	lab._preview()
	await process_frame
	assert(lab.playing and lab.big.visible)
	lab._pause()
	assert(not lab.big.visible)
	print("THEATER_EDIT_OK")
	lab._proceed("new")
	lab._add("background","night")
	lab._seek(3)
	lab._add("effect","anger")
	lab._seek(3.5)
	var fx = lab._item()
	var alpha = fx.tracks.alpha.duplicate(true)
	assert(fx.tracks.position.is_empty())
	drag(Vector2(508,173.5),Vector2(565,202))
	for t in [0.0,3.0,3.5,4.4,4.5]:
		var pose = lab.Film.sample(fx,t)
		assert(is_equal_approx(pose.x,760) and is_equal_approx(pose.y,320))
		if t==0.0 or t==4.5:assert(pose.alpha==0)
		elif t==4.4:assert(pose.alpha>0 and pose.alpha<1)
		else:assert(pose.alpha==1)
	assert(fx.tracks.alpha==alpha and fx.tracks.position.is_empty())
	# 点击属性菱形开启动画，3.5 秒处改位置，0 秒保留原状。
	click(Vector2(850,162))
	assert(lab.key_panel.visible and fx.tracks.position.size()==2)
	drag(Vector2(299,206),Vector2(329,206))
	assert(is_equal_approx(lab.Film.sample(fx,0).x,760))
	assert(is_equal_approx(lab.Film.sample(fx,3.5).x,840))
	assert(fx.tracks.alpha==alpha and fx.tracks.rotation.is_empty() and fx.tracks.scale.is_empty())
	var moves = fx.tracks.position.duplicate(true)
	lab._seek(4)
	click(Vector2(530,194))
	lab._edit("r",30)
	lab._edit("scale",1.3)
	assert(fx.tracks.position==moves and fx.tracks.scale.is_empty())
	assert(fx.tracks.rotation.size()==2 and fx.base.sx==1.3)
	assert(fx.tracks.alpha==alpha)
	await process_frame
	await snap("tracks")
	click(Vector2(570,129))
	assert(not lab.key_panel.visible)
	var all_tracks = fx.tracks.duplicate(true)
	var center = lab.canvas.position + lab.canvas.ratio*Vector2(840,320)
	drag(center,center+Vector2(57,0))
	assert(fx.tracks==all_tracks)
	assert(is_equal_approx(lab.Film.sample(fx,3.5).x,960))
	assert(is_equal_approx(lab.Film.sample(fx,0).x,880))
	lab._write(temp)
	lab._open(temp)
	assert(lab.doc.format=="PlantStage2")
	assert(lab._item().tracks==all_tracks)
	assert(is_equal_approx(lab.Film.sample(lab._item(),0).x,880))
	lab._seek(4.0)
	lab._animation_toggle("position")
	assert(lab.clear_dialog.visible)
	lab.clear_dialog.hide()
	lab._disable_channel()
	assert(lab._item().tracks.position.is_empty() and is_equal_approx(lab._item().base.x,960))
	assert(lab._item().tracks.rotation==all_tracks.rotation)
	lab._undo()
	assert(lab._item().tracks==all_tracks)
	print("THEATER_INDEPENDENT_TRACKS_OK")
	lab._proceed("new")
	lab._add("background","pool")
	lab._add("actor","sun")
	for num in 8:
		if num==7:
			var previous = lab.selected
			lab._select(1)
			lab._edit("scale",2.0)
			lab._select(previous)
		lab._preset(num)
		assert(has_animation(lab._item()))
		assert((lab.selected==1)==(num>=6))
		lab._undo()
		assert(lab._item().asset=="sun" and not has_animation(lab._item()))
	lab._undo() # 撤回拉远预设的测试起始变焦，按默认取景绘制地块。
	lab._add("actor","zombie")
	lab._command("copy")
	lab._command("down")
	assert(lab.doc.layers[2].id==lab.selected)
	lab._command("remove")
	lab._edit("locked",true)
	lab._command("remove")
	assert(lab.doc.layers.size()==4)
	lab._edit("locked",false)
	lab._add("prop","gift")
	lab.library.choose(3)
	lab._add("brush","g")
	drag(Vector2(219,63),Vector2(262,63))
	assert(lab.doc.tiles.size()==2)
	lab._undo()
	assert(lab.doc.tiles.is_empty())
	lab._redo()
	assert(lab.doc.tiles.size()==2)
	mouse(Vector2(219,63),true,MOUSE_BUTTON_RIGHT)
	mouse(Vector2(219,63),false,MOUSE_BUTTON_RIGHT)
	assert(lab.doc.tiles.size()==1)
	lab.library.choose(5)
	lab._add("effect","heart")
	lab._seek(0.6)
	await process_frame
	await snap("effect")
	lab._seek(0)
	lab._add("audio","chime")
	lab._edit("volume",0.55)
	lab._move_clip(lab.selected,0.75)
	assert(lab.stage.audio_clips().size()==1)
	lab._add("subtitle","")
	lab._edit("text","今晚的阳光呢？")
	lab._edit("font",47)
	lab._seek(1)
	for i in 3:await process_frame
	await snap("caption")
	lab._import("prop",ProjectSettings.globalize_path("res://assets/image/garden/Present.png"))
	lab._import("audio",ProjectSettings.globalize_path("res://assets/audio/SFX/item/chime.ogg"))
	assert(lab.archive.blobs.size()==2)
	lab._write(temp)
	assert(lab.revision==lab.saved_revision)
	lab._save()
	var count = lab.doc.layers.size()
	lab._proceed("new")
	lab._open(temp)
	assert(lab.doc.layers.size()==count and lab.archive.media.size()==2)
	assert(lab.stage.audio_clips().size()==2 and lab.doc.tiles.size()==1)
	var broken = lab.Archive.new()
	assert(broken.read("res://project.godot",lab.Actor.ITEMS).is_empty())
	DirAccess.remove_absolute(temp)
	lab._proceed("demo")
	lab._seek(4.1)
	lab._preset(7)
	assert(lab._item().kind=="camera")
	lab._undo()
	lab._preset(3)
	var keys = lab._item().tracks.duplicate(true)
	lab._preset(3)
	assert(lab._item().tracks==keys)
	lab._undo()
	lab.notice.hide()
	lab._seek(6.5)
	lab.library.choose(0)
	await process_frame
	await snap("question")
	lab._seek(9.9)
	await snap("ending")
	lab._toggle()
	for i in 10:await process_frame
	assert(not lab.playing)
	lab.queue_free()
	await process_frame
	assert(auto_accept_quit==saved_flag)
	await _stop_test_sounds()
	print("THEATER_TEST_OK")
	quit()
