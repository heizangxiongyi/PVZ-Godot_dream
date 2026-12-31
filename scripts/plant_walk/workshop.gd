extends "res://scripts/plant_walk/play_lab.gd"
## 地形、墙、出生点与机关构成作品，走步和电路状态只属于当前试玩。
const Cast := preload("res://scripts/plant_walk/workshop_cast.gd")
const Squad := preload("res://scripts/plant_walk/workshop_party.gd")
const Shots := preload("res://scripts/plant_walk/workshop_shots.gd")
const Ice := preload("res://scripts/plant_walk/workshop_ice.gd")
const Blueprints := preload("res://scripts/plant_walk/workshop_blueprints.gd")
const Wiring := preload("res://scripts/plant_walk/workshop_wiring.gd")
const Radio := preload("res://scripts/plant_walk/workshop_radio.gd")
const Wires := preload("res://scripts/plant_walk/workshop_wires.gd")
const Stamp := preload("res://scripts/plant_walk/workshop_stamp.gd")
const River := preload("res://scripts/plant_walk/workshop_river.gd")
const Layout := preload("res://scripts/plant_walk/workshop_layout.gd")
const Rules := preload("res://scripts/plant_walk/workshop_rules.gd")
const Levels := preload("res://scripts/plant_walk/workshop_levels.gd")
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
const PanelUI := preload("res://scripts/plant_walk/workshop_panel.gd")
const UI := preload("res://scripts/plant_walk/workshop_toolbar.gd")
const Props := preload("res://scripts/plant_walk/workshop_props.gd")
@onready var ui: UI = $HUD
@onready var props: Props = $Mechanisms
const CastScene := preload("res://scenes/plant_walk/workshop_cast.tscn")
var cast: Cast
var last_direction := Vector2i.ZERO
var follow_player := false
var squad := Squad.new()
var shots := Shots.new()
var frost := Ice.new()
var party: Array[String] = []
var slot_index := 0
var rules := Rules.new()
var edit_rules := Rules.new()
var wires := {}
var cables := Wires.new()
var cable_update := false
var wire_check := {}
var store := Store.new()
var dialog := PanelUI.new()
var examples := Levels.all_maps()
var sample := {}
var example := 0
var source_example := -1
var map_title := ""
var clue := ""
var spawn := Vector2i.ZERO
var objects := {}
var pending := {}
var dirty := false
var draft_pending := false
var save_timer := Timer.new()
var anchor := Vector2i(-1,-1)
var copied := {}
var original_stamp := {}
var plan_examples := Stamp.examples()
var shelf: Blueprints
var paste_layer := Stamp.Layer.ALL
var preview_origin := Vector2i.ZERO
var zoom_floor := 0.4
var drag_tool := ""
var overlay := Node2D.new()
var tile_icons := {}


func _ready() -> void:
	super._ready()
	ground.add_child(River.new())
	ground.add_child(frost)
	party = store.load_party(Cast.CARDS.keys(),Cast.DEFAULT)
	# 原样板只留下给墙体遮挡和镜头使用的脚底锚点。
	pot.hide()
	pot.process_mode = Node.PROCESS_MODE_DISABLED
	dialog.visibility_changed.connect(_pause_cast)
	add_child(shots)
	squad.build(ui)
	if touch_pad:
		touch_pad.slots = squad.slots
		hud.fit.disconnect(_fit)
		hud.fit.connect(_mobile_overview)
	add_child(cables)
	move_child(cables,props.get_index())
	cables.z_index = 1
	shelf = Blueprints.new(store.blueprint_directory())
	sample = {"name":"地形样板","rows":original,"walls":walls.blocks.keys(),"spawn":cell,"objects":{}}
	ui.add_child(dialog)
	ui.command.connect(_command)
	add_child(overlay)
	overlay.z_index = 212
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for terrain in Ground.TYPES:
		tile_icons[terrain] = Ground.preview(terrain)
	overlay.draw.connect(_draw_editor)
	save_timer.one_shot = true
	save_timer.wait_time = 0.65
	save_timer.timeout.connect(_flush)
	add_child(save_timer)
	_load_map(examples[0],0,false)


func _snapshot() -> Dictionary:
	return {"name":map_title, "hint":clue, "spawn":spawn, "rows":ground.rows.duplicate(),
			"walls":walls.blocks.keys(), "objects":objects.duplicate(), "wires":wires.duplicate()}


func _apply_layout(data: Dictionary) -> void:
	var different := ground.dimensions() != Vector2i(data.rows[0].length(),data.rows.size())
	ground.rows = data.rows.duplicate()
	if different:
		# 缩小边界前先卸下旧墙，避免越界墙体留在存档里。
		walls.replace([])
		walls.bounds = Rect2i(Vector2i.ZERO,ground.dimensions())
		extent = Vector2(ground.dimensions()*TILE)
		queue_redraw()
	walls.replace(data.walls)
	objects = data.objects.duplicate()
	wires = data.get("wires",{}).duplicate()
	spawn = data.spawn
	cell = spawn
	if different:
		_fit()


func _load_map(data: Dictionary, index: int, edit: bool) -> void:
	dialog.hide()
	_release()
	_cancel_walk()
	past.clear()
	future.clear()
	preview_origin = Vector2i.ZERO
	map_title = data.name
	clue = data.get("hint","")
	example = index
	source_example = index
	dirty = false
	draft_pending = false
	save_timer.stop()
	_apply_layout(data)
	ui.choose("g" if edit and objects.is_empty() else "box")
	grid = edit
	walk_grid = false
	_switch(edit)
	queue_redraw()


func _cancel_walk() -> void:
	if walk and walk.is_valid():
		walk.kill()
	walk = null


func _switch(edit: bool) -> void:
	_release()
	_cancel_walk()
	editing = edit
	cell = spawn
	pot.position = _foot()
	pot.hide()
	walls.preview(cell,false)
	floor_visible = edit and ui.brush != UI.WALL
	walls.show_floor(floor_visible)
	shots.clear()
	frost.clear()
	if not edit:
		if is_instance_valid(cast):
			cast.free()
		cast = CastScene.instantiate() as Cast
		cast.anchor = pot
		cast.pointer_position = get_viewport().get_mouse_position()
		add_child(cast)
		if touch_pad:
			cast.install_touch(touch_pad)
		shots.setup(rules,cast)
	cast.visible = not edit
	_pause_cast()
	squad.strip.visible = not edit
	ui.mode(edit)
	ui.set_tool("brush")
	if edit:
		_sync_edit_wires()
	else:
		rules.setup(_snapshot())
		cast.select(party[slot_index])
		squad.refresh(party,slot_index)
		_chill()
		walls.follow(pot,0)
		_sync_play_wires()
		if not clue.is_empty():
			ui.play_hint = "WASD 移动    " + clue
		elif "D" in "".join(ground.rows):
			ui.play_hint = "WASD 移动    推箱搭桥，或用冰豌豆过河。Ctrl+Z 撤回。"
		elif objects.values().has("goal"):
			ui.play_hint = "WASD 移动，走到星星。"
		else:
			ui.play_hint = "自由试玩    WASD 移动    E 继续编辑"
		if touch_pad:
			ui.play_hint = "左杆移动 · 右杆瞄准 · 点头像换人    " + clue
	props.sync(objects,rules,editing)
	_update_title()
	_refresh()
	_fit()
	if not edit:
		_follow_at_default_zoom()


func _pause_cast() -> void:
	if is_instance_valid(cast):
		cast.enabled = not editing and not dialog.visible
		if touch_pad:
			touch_pad.visible = cast.enabled and not rules.won
		cast.process_mode = Node.PROCESS_MODE_INHERIT if cast.enabled else Node.PROCESS_MODE_DISABLED


func _follow_at_default_zoom() -> void:
	panning = false
	overview = false
	follow_player = true
	camera.zoom = cast.default_camera_zoom
	camera.position = pot.position-Vector2(0,22)
	_clamp_camera()
	_refresh()


func _change_mode() -> void:
	if editing:
		grid = walk_grid
		_switch(false)
		if rules.has_radio():
			for at: Vector2i in objects:
				if not Radio.is_radio(objects[at]):
					continue
				var receiver := rules.radio_at(at)
				if not receiver.error.is_empty():
					ui.report("第 %d 行第 %d 列 · %d 档%s    按 E、T 检查。" % [at.y+1,at.x+1,receiver.band,receiver.error],5)
					return
		for channel in [1,2]:
			var info := Wiring.diagnose(objects,channel,rules)
			if not info.faults.is_empty():
				var loc: Vector2i = info.faults[0]
				ui.report("第 %d 行第 %d 列 · %s    按 E，再按 C 检查线路。" % [loc.y+1,loc.x+1,rules.logic_at(loc).error],5)
				break
			if not info.cut.is_empty() or not info.missing.is_empty():
				ui.report("%d 号线路未接好，按 E 再按 C 查看红圈。" % channel,5)
				break
			if info.gates > 0 and not rules.wired(channel) and not rules.has_radio():
				var kinds := objects.values()
				if not kinds.has("plate"+str(channel)) and not kinds.has("lever"+str(channel)):
					ui.report("%d 号闸门没有同组开关或压板，暂时无法打开。" % channel,5)
	else:
		walk_grid = grid
		grid = true
		_switch(true)


func _sync_play_wires() -> void:
	cables.sync(wires,objects,rules,false)
	ui.circuit(rules,objects)
	_inspect_part()


func _request_wires() -> void:
	if not cable_update:
		cable_update = true
		_sync_edit_wires.call_deferred()


func _sync_edit_wires() -> void:
	cable_update = false
	if not editing:
		return
	edit_rules.setup(_snapshot())
	cables.sync(wires,objects,edit_rules,true)
	_wire_focus()
	_inspect_part()
	overlay.queue_redraw()


func _wire_focus() -> void:
	if ui.tool == "wire":
		wire_check = Wiring.diagnose(objects,ui.wire_channel,edit_rules)
		ui.wire_summary(wire_check)
	cables.focus_at(hover,ui.wire_channel if ui.tool == "wire" else 0)


func _update_title() -> void:
	var prefix := "花园工坊    " if example < 0 else "花园工坊    %02d   " % (example+1)
	ui.title.text = prefix + map_title + ("  *" if dirty else "")
	ui.title.tooltip_text = map_title + ("   尚未手动保存" if dirty else "")


func _refresh() -> void:
	_inspect_part()
	if editing and ui.tool != "wire":
		cables.focus_at(hover,0)
	guides.queue_redraw()
	overlay.queue_redraw()


func _mobile_overview() -> void:
	if not editing and overview:
		_follow_at_default_zoom()
	else:
		_fit()
		if not editing:
			ui.report("再次点「全景」切回跟随镜头。",2.5)


func _fit() -> void:
	follow_player = false
	super._fit()
	if not editing:
		# 试玩时给右侧出战栏保留宽度。编辑模式仍铺满整个工作区。
		var free_width := get_viewport_rect().size.x-170.0
		var max_zoom := maxf(1,floorf(free_width/extent.x*TILE))/TILE
		# 全景中的地图应位于两个摇杆上方，任何角落的角色都能看见。
		if touch_pad:
			var free_height := get_viewport_rect().size.y-268.0
			max_zoom = minf(max_zoom,maxf(1,floorf(free_height/(extent.y+headroom)*TILE))/TILE)
		camera.zoom = Vector2.ONE*minf(camera.zoom.x,max_zoom)
		camera.position = (extent-Vector2(0,headroom))*0.5 + Vector2(55,78 if touch_pad else -6)/camera.zoom
		camera.force_update_scroll()
	zoom_floor = camera.zoom.x
	overlay.queue_redraw()


func _zoom(factor: float) -> void:
	if not editing:
		overview = false
		camera.zoom = Vector2.ONE * clampf(camera.zoom.x * factor,Cast.MIN_ZOOM_FACTOR,Cast.MAX_ZOOM_FACTOR)
		if follow_player:
			camera.position = pot.position-Vector2(0,22)
		_clamp_camera()
		_refresh()
		return
	var before := get_global_mouse_position()
	var zoom := camera.zoom.x * factor
	if zoom <= zoom_floor + 0.001:
		_fit()
		return
	overview = false
	camera.zoom = Vector2.ONE * minf(zoom,2.8)
	camera.force_update_scroll()
	camera.position += before - get_global_mouse_position()
	_clamp_camera()
	_refresh()


func _can_step(from: Vector2i, dir: Vector2i) -> bool:
	return from == rules.player and rules.can_step(dir)


func _step(dir: Vector2i) -> void:
	if editing or dialog.visible:
		return
	if not _can_step(cell,dir):
		if rules.is_deep(cell+dir) and not rules.bridges.has(cell+dir) and not rules.ice.has(cell+dir):
			ui.report("前方是深水。切换冰豌豆结冰，或推木箱搭桥。",2)
		elif objects.get(cell+dir,"") in Store.BUSHES and not rules.ashes.has(cell+dir):
			var hint := "切到火豌豆，对准灌木按住右杆发射。" if touch_pad else "用火豌豆瞄准灌木，左键发射。"
			ui.report("等火焰熄灭再通过。" if rules.burning.has(cell+dir) else hint,1.2)
		return
	var count := rules.bridges.size()
	last_direction = dir
	cell += dir
	var seconds := Cast.STEP_TIME * (_foot()-pot.position).length() / TILE
	walk = cast.walk_to(cell)
	rules.move(dir)
	_chill()
	if rules.bridges.size() > count:
		var more := rules.is_deep(cell+dir*2) and not rules.bridges.has(cell+dir*2)
		ui.report("再推一只木箱过桥，接着往前铺。" if more else "浮桥已铺好，可以通过了。",2.2)
	props.sync(objects,rules,false,seconds)
	_sync_play_wires()
	overlay.queue_redraw()
	if rules.won:
		if touch_pad:
			touch_pad.hide()
		walk.finished.connect(_finish,CONNECT_ONE_SHOT)


func _finish() -> void:
	if rules.won and not editing and not dialog.visible:
		_page("won")


func _backstep() -> void:
	if not rules.undo():
		return
	if touch_pad:
		_pause_cast()
	shots.clear()
	cast.clear_projectiles()
	frost.clear()
	frost.sync(rules.ice,0)
	ui.notice = 0.0
	_cancel_walk()
	cell = rules.player
	pot.position = _foot()
	cast.sync_position()
	props.sync(objects,rules,false)
	_sync_play_wires()
	if not overview:
		camera.position = pot.position
		_clamp_camera()
	_refresh()


func _process(delta: float) -> void:
	if dialog.visible:
		return
	if not editing and not rules.won:
		_tick_play(delta)
	var old_hover := hover
	super._process(delta)
	if hover != old_hover:
		_inspect_part()
		if editing and ui.tool == "wire":
			cables.focus_at(hover,ui.wire_channel)
		if editing and ui.tool == "paste" and walls.bounds.encloses(Rect2i(hover,copied.size)):
			preview_origin = hover
		overlay.queue_redraw()
	if editing and (ui.tool in ["select","paste","wire"] or drag_tool != "" or ground.at(hover)=="D"):
		walls.preview(cell,false)


func _chill() -> void:
	if cast.active == "ice":
		# 仅登场和完成逻辑移动时刷新，原地停留不无限续冰。
		rules.freeze_cross()
		frost.sync(rules.ice,0.0)


func _select_slot(index: int) -> void:
	if editing or dialog.visible or rules.won or index < 0 or index >= party.size():
		return
	var id := party[index]
	var changed := id != cast.active
	slot_index = index
	if changed:
		cast.select(id)
		_chill()
		shots.switch_in()
	squad.refresh(party,index)
	if changed:
		var move: String = "点右杆引爆" if touch_pad and id=="cherry" else Cast.CARDS[id][2]
		ui.report("%s    %s" % [Cast.CARDS[id][0],move],1.25)


func _tick_play(delta: float) -> void:
	cast.advance(delta,panning)
	squad.update_timers(party,cast)
	var burning := rules.burning.size()
	var changed := rules.advance_time(delta)
	if cell != rules.player:
		_cancel_walk()
		cell = rules.player
		pot.position = _foot()
		cast.sync_position()
		if not overview:
			camera.position = pot.position
			_clamp_camera()
		_sync_play_wires()
		props.sync(objects,rules,false)
		ui.report("脚下的冰融化了，已返回最近的安全格。",2.5)
	if changed and burning != rules.burning.size():
		# 只更新树篱，避免打断同时在滑动的箱子。
		props.update_bushes(rules)
		overlay.queue_redraw()
	props.fire_progress(rules)
	frost.sync(rules.ice,delta)


func _inspect_part() -> void:
	ui.inspection = ""
	var key: String = objects.get(hover,"")
	if editing and ui.tool in ["paste","select","rect","fill"]:
		return
	var state := edit_rules if editing else rules
	if key in Store.BUSHES:
		if editing or not rules.ashes.has(hover):
			ui.inspection = ui.tool_name(key) + ("    正在燃烧" if not editing and rules.burning.has(hover) else "    火豌豆可点燃")
		return
	if Radio.is_radio(key):
		var signal_info := state.radio_at(hover)
		if not signal_info.is_empty():
			ui.inspection = Radio.describe(signal_info,editing)
		return
	if not Wiring.is_part(key):
		return
	var info := state.logic_at(hover)
	if not info.is_empty():
		ui.inspection = Wiring.status(key,info,editing)


func _drive_player() -> void:
	if editing:
		return
	if not rules.won and not Input.is_key_pressed(KEY_CTRL):
		var dir := cast._movement_direction()
		if dir != Vector2i.ZERO:
			if not walk or not walk.is_running():
				_step(dir)
			elif dir.x != 0 and dir.y != 0:
				# 直行中补按另一轴，保持探路的斜行手感，不能切过墙角或推箱。
				var extra := dir-last_direction
				if extra.length_squared() == 1 and rules._clear(cell-last_direction+extra) and rules._clear(cell+extra):
					_cancel_walk()
					_step(extra)
					last_direction = dir
	if follow_player and not panning:
		camera.position = pot.position - Vector2(0,22)
		_clamp_camera()


func _clamp_camera() -> void:
	if editing:
		super._clamp_camera()
		return
	# 镜头到达最右列时，在角色右侧给编队头像留出位置。
	var half := get_viewport_rect().size * 0.5
	var margin := ((half-Vector2(60,110))/camera.zoom).min(extent*0.5)
	var limit := extent-margin+Vector2(80.0/camera.zoom.x,0)
	if touch_pad:
		# 贴近地图底角时让角色脚底停在摇杆上方。
		limit.y += 117.0 / camera.zoom.y
	camera.position = camera.position.clamp(margin-Vector2(0,TILE),limit)
	camera.force_update_scroll()


func _release() -> void:
	super._release()
	if is_instance_valid(cast):
		cast.stop_input()
	drag_tool = ""
	overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventMouse and is_instance_valid(cast):
		cast.pointer_position = event.position
	if event is InputEventMouseButton and is_instance_valid(cast):
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			cast._stop_attack_hold()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			cast.held_aim = event.pressed and cast.enabled
	# 对话框里的 Ctrl+Z 交给文本框。胜利后也允许直接撤回最后一步。
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and not event.alt_pressed:
		if event.keycode == KEY_Z and not event.shift_pressed and (not dialog.visible or dialog.page == "won"):
			get_viewport().set_input_as_handled()
			if editing:
				_history(false)
			else:
				dialog.hide()
				_backstep()
			return
	if dialog.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			dialog.hide()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and drag_tool != "":
		var end := _point(event.position)
		if not ground.at(end).is_empty():
			if drag_tool == "wire":
				stroke_started = false
				_write_wire(Wiring.path(anchor,end,true),false)
			else:
				_finish_rect(_selection(end))
		_release()
		return
	super._input(event)


func _unhandled_input(event: InputEvent) -> void:
	if dialog.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if not editing and event.ctrl_pressed and event.keycode in [KEY_0,KEY_KP_0]:
			_follow_at_default_zoom()
			return
		if event.ctrl_pressed and event.keycode == KEY_S:
			_page("save")
			return
		if editing and not event.ctrl_pressed and not event.alt_pressed:
			if event.keycode == KEY_T:
				_command("radio")
				return
			if ui.radio_mode and ui.tool=="brush" and event.keycode in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
				ui.radio.shift_band(1 if event.keycode==KEY_BRACKETRIGHT else -1)
				return
			if event.keycode == KEY_L:
				_command("logic")
				return
			if event.keycode == KEY_X and ui.part_mode and ui.tool == "brush":
				_command("reverse_part")
				return
			if event.keycode == KEY_C:
				_command("wire")
				return
			if ui.tool == "wire" and event.keycode in [KEY_1,KEY_2]:
				_command("wire1" if event.keycode == KEY_1 else "wire2")
				return
		if event.keycode == KEY_TAB and editing:
			_command("layer")
			return
		if editing and event.ctrl_pressed and event.keycode == KEY_V:
			_command("paste")
			return
		if editing and ui.tool == "paste" and not event.ctrl_pressed and not event.alt_pressed:
			var shortcuts := {KEY_Q:"ccw",KEY_R:"rotate",KEY_H:"flip_h",KEY_V:"flip_v"}
			if shortcuts.has(event.keycode):
				_command(shortcuts[event.keycode])
				return
		if not editing:
			if not event.ctrl_pressed and not event.alt_pressed:
				if event.keycode in [KEY_1,KEY_2,KEY_3,KEY_4]:
					_select_slot(event.keycode-KEY_1)
					return
				if event.keycode == KEY_Q:
					_command("party")
					return
			if event.keycode == KEY_R:
				_command("retry")
				return
		elif event.keycode == KEY_ESCAPE and ui.tool != "brush":
			_command("brush")
			return
	if event is InputEventMouseButton and event.pressed and not editing and not panning and not rules.won:
		if touch_pad and event.button_index == MOUSE_BUTTON_LEFT:
			return
		if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			cast.pointer(event)
			return
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(Cast.ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/Cast.ZOOM_STEP)
			return
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			follow_player = false
	if event is InputEventMouseButton and event.pressed and editing and not drawing and not panning:
		var at := _point(event.position)
		if not ground.at(at).is_empty() and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			var right: bool = event.button_index == MOUSE_BUTTON_RIGHT
			if ui.tool == "brush" and not right and event.shift_pressed and Radio.is_radio(objects.get(at,"")):
				_release()
				ui.choose(objects[at])
				return
			if ui.tool == "wire":
				if event.shift_pressed and not right:
					anchor = at
					drag_tool = "wire"
					_refresh()
				else:
					drawing = true
					erasing = right
					last_paint = at
					stroke_started = false
					_stroke(at)
				return
			if ui.tool == "paste" or (right and ui.tool=="select"):
				if right:
					_command("brush")
				else:
					_paste(at)
				return
			if not right and ui.tool == "fill":
				if ground.at(at) != ui.brush:
					var painted := false
					var skipped := 0
					for tile in Layout.region(ground.rows,at):
						if not _can_paint_ground(tile,ui.brush):
							skipped += 1
							continue
						if not painted:
							_remember()
							painted = true
						ground.paint(tile,ui.brush)
					if painted:
						_changed()
					if skipped:
						ui.report("深水已跳过 %d 个有建筑、机关或出生点的格子。" % skipped)
				return
			if not right and (ui.tool in ["rect","select"] or (event.shift_pressed and not ui.object_mode)):
				anchor = at
				drag_tool = "select" if ui.tool == "select" else "rect"
				_refresh()
				return
			if ui.object_mode:
				drawing = true
				erasing = right
				last_paint = at
				stroke_started = false
				_stroke(at)
				return
	super._unhandled_input(event)


func _stroke(point: Vector2i) -> void:
	if ui.tool != "wire":
		super._stroke(point)
		return
	if not walls.bounds.has_point(point):
		last_paint = Vector2i(-1,-1)
		return
	if not walls.bounds.has_point(last_paint):
		last_paint = point
	_write_wire(Wiring.path(last_paint,point),erasing)
	last_paint = point


func _set_mask(pos: Vector2i, mask: int) -> void:
	if mask == 0:
		wires.erase(pos)
	else:
		wires[pos] = mask


func _write_wire(path: Array, remove: bool) -> void:
	var modified := false
	for at: Vector2i in path:
		var current: int = wires.get(at,0)
		var mask := current & ~ui.wire_channel if remove else current | ui.wire_channel
		if current == mask:
			continue
		if not stroke_started:
			_remember()
			stroke_started = true
		_set_mask(at,mask)
		modified = true
	if modified:
		_changed()


func _wiring_action(action: String) -> void:
	_release()
	if action == "wire" and ui.tool == "wire":
		ui.set_tool("brush")
		_refresh()
		return
	if ui.brush == UI.WALL:
		ui.choose("g")
	ui.set_tool("wire")
	if action in ["wire1","wire2"]:
		ui.select_wire(int(action.right(1)))
	elif action == "autowire":
		if cable_update:
			_sync_edit_wires()
		var nodes := Wiring.endpoints(objects,ui.wire_channel,edit_rules)
		var path := Wiring.connect_all(nodes,walls.blocks,wires,ui.wire_channel,edit_rules)
		if not path.is_empty() and _would_loop(nodes,path):
			ui.report("全部接线会造成环路，请手动连接各组。",4)
			return
		stroke_started = false
		_write_wire(path,false)
		if nodes.size() < 2:
			ui.report("请先放置至少两个同号端点。")
		elif path.is_empty():
			ui.report("这些端点已经接通，保留原来的走线。")
		else:
			ui.report("已连接 %d 个端点    Ctrl+Z 可撤销" % nodes.size())
	elif action == "unwire":
		stroke_started = false
		_write_wire(wires.keys(),true)
		if stroke_started:
			if edit_rules.has_radio():
				ui.report("已清除 %d 号导线。无线信号保留。" % ui.wire_channel)
			else:
				ui.report("已恢复 %d 号机关同号联动    Ctrl+Z 可撤销" % ui.wire_channel)
		else:
			ui.report("当前颜色没有导线。")
	_sync_edit_wires()
	_refresh()


func _would_loop(nodes: Array[Vector2i], path: Array[Vector2i]) -> bool:
	var parts: Array[Vector2i] = []
	for loc in nodes:
		if Wiring.is_part(objects[loc]):
			parts.append(loc)
	if parts.size() < 2:
		return false
	var data := _snapshot()
	for loc in path:
		data.wires[loc] = data.wires.get(loc,0) | ui.wire_channel
	var projected := Rules.new()
	projected.setup(data)
	for loc in parts:
		if projected.logic_at(loc).error == "线路有环" and edit_rules.logic_at(loc).error != "线路有环":
			return true
	return false


func _can_paint_ground(tile: Vector2i, key: String) -> bool:
	return Store.can_place(key,tile == spawn or walls.has_wall(tile) or objects.has(tile))


func _paint(tile: Vector2i) -> void:
	var key := ui.brush
	if not erasing and (key == UI.WALL or ui.object_mode) and ground.at(tile) == "D":
		ui.report("这里是深水。请把木箱放在岸上，再在试玩中推入水里。")
		return
	if not _can_paint_ground(tile,key):
		ui.report("请先移开墙体、机关或出生点，再铺深水。")
		return
	if key == UI.WALL:
		if objects.has(tile) and not erasing:
			ui.report("先用机关栏右键移除这个物件。")
			return
		if has_invalid_wall(tile):
			return
	elif ui.object_mode:
		if erasing:
			if not objects.has(tile):
				return
		elif walls.has_wall(tile) or tile == spawn or (key == "spawn" and objects.has(tile)):
			ui.report("请选择没有墙体、机关或出生点的格子。")
			return
		elif objects.get(tile,"") == key:
			return
	elif ground.at(tile) == key:
		return
	if not stroke_started:
		_remember()
		stroke_started = true
		if not erasing and Radio.is_radio(key) and not edit_rules.has_radio():
			ui.report("无线地图请实际接线或配对，同号自动联动已停用。",4)
	if key == UI.WALL:
		walls.set_wall(tile,not erasing)
	elif ui.object_mode:
		if erasing:
			objects.erase(tile)
		elif key == "spawn":
			spawn = tile
			cell = tile
		else:
			objects[tile] = key
			# 新元件自带两个接点。右键移除元件时保留独立的布线层。
			if Wiring.is_part(key):
				wires[tile] = 3
		props.sync(objects,null,true)
	else:
		ground.paint(tile,key)
	_changed()


func has_invalid_wall(tile: Vector2i) -> bool:
	return tile == spawn or walls.has_wall(tile) == (not erasing)


func _changed() -> void:
	_request_wires()
	if example >= 0:
		example = -1
		clue = ""
	dirty = true
	draft_pending = true
	save_timer.start()
	_update_title()
	_refresh()


func _flush() -> bool:
	if not draft_pending:
		return true
	if store.save_slot(0,_snapshot()):
		draft_pending = false
		return true
	ui.report("草稿未保存  "+store.error,6)
	return false


func _history(redo: bool) -> void:
	_release()
	var source := future if redo else past
	var target := past if redo else future
	if not source.is_empty():
		if ui.tool == "paste":
			ui.set_tool("brush")
		target.push_back(_snapshot())
		var state: Dictionary = source.pop_back()
		_apply_layout(state)
		props.sync(objects,null,true)
		_request_wires()
		if _matches_source_example():
			# 回到原样时同步恢复示范关的提示和下一关入口。
			example = source_example
			clue = examples[example].hint
			dirty = false
			draft_pending = false
			save_timer.stop()
			_update_title()
			_refresh()
		else:
			_changed()


func _matches_source_example() -> bool:
	if source_example < 0:
		return false
	var source: Dictionary = examples[source_example]
	if wires != source.get("wires",{}) or ground.rows != source.rows or spawn != source.spawn or objects != source.objects:
		return false
	if walls.blocks.size() != source.walls.size():
		return false
	for pos: Vector2i in source.walls:
		if not walls.has_wall(pos):
			return false
	return true


func _selection(end: Vector2i) -> Rect2i:
	return Rect2i(anchor.min(end),(anchor-end).abs()+Vector2i.ONE)


func _finish_rect(area: Rect2i) -> void:
	if drag_tool == "select":
		copied = {"size":area.size,"cells":[]}
		for y in area.size.y:
			for x in area.size.x:
				var offset := Vector2i(x,y)
				var src := area.position+offset
				var item := [offset,ground.at(src),walls.has_wall(src),objects.get(src,"")]
				if wires.has(src):
					item.append(wires[src])
				copied.cells.append(item)
		_begin_stamp(copied,area.position)
		return
	erasing = false
	stroke_started = false
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			_paint(Vector2i(x,y))


func _begin_stamp(source: Dictionary, at: Vector2i) -> void:
	original_stamp = source.duplicate(true)
	copied = source
	paste_layer = Stamp.Layer.ALL
	preview_origin = at
	_command("paste")


func _update_stamp() -> void:
	ui.show_stamp(copied.size,paste_layer)
	if copied.size.x > ground.dimensions().x or copied.size.y > ground.dimensions().y:
		ui.report("图纸太大，请尝试旋转或扩建地图。",4)
	_refresh()


func _merged(item: Array, dst: Vector2i) -> Array:
	var current := [ground.at(dst),walls.has_wall(dst),objects.get(dst,""),wires.get(dst,0)]
	return Stamp.merge(item,paste_layer,current,dst==spawn)


func _paste(at: Vector2i) -> void:
	var dst := Rect2i(at,copied.size)
	if not walls.bounds.encloses(dst):
		ui.report("选区超出地图，请移动选区或旋转后再放置。")
		return
	var changed := false
	var conflicts := 0
	for item: Array in copied.cells:
		var tile: Vector2i = at + item[0]
		var merged := _merged(item,tile)
		if merged.is_empty():
			conflicts += 1
			continue
		if merged[0] == ground.at(tile) and merged[1] == walls.has_wall(tile) and merged[2] == objects.get(tile,"") and merged[3] == wires.get(tile,0):
			continue
		if not changed:
			_remember()
			changed = true
		ground.paint(tile,merged[0])
		walls.set_wall(tile,merged[1])
		_set_mask(tile,merged[3])
		if merged[2] == "":
			objects.erase(tile)
		else:
			objects[tile] = merged[2]
	if changed:
		props.sync(objects,null,true)
		_changed()
	if conflicts > 0:
		ui.report("跳过 %d 格深水冲突，其余位置按预览放置。" % conflicts)
	elif changed:
		ui.report("已放置    Ctrl+Z 撤销    右键结束",1.2)
	else:
		ui.report("目标位置没有变化。",1.2)


func _draw_editor() -> void:
	var width := 2.0 / camera.zoom.x
	if not editing:
		# 物件若恰好位于高墙背后，在墙顶显示缩略标识。
		for loc: Vector2i in objects:
			if objects[loc] != "box" and not rules.ashes.has(loc) and walls.has_wall(loc+Vector2i.DOWN) and loc != cell:
				_badge(loc,objects[loc])
		for loc: Vector2i in rules.boxes:
			if walls.has_wall(loc+Vector2i.DOWN) and loc != cell:
				_badge(loc,"box")
		return
	_badge(spawn,"spawn")
	if ui.tool == "wire":
		_draw_wire_tools(width)
		return
	var valid := not ground.at(hover).is_empty()
	var area := Rect2i()
	if valid and drag_tool != "":
		area = _selection(hover)
	elif ui.tool == "paste":
		# 鼠标移向工具栏时保留最后一个合法预览，旋转后仍可对照地图。
		var limit: Vector2i = (ground.dimensions()-copied.size).max(Vector2i.ZERO)
		var origin := hover if valid else preview_origin.clamp(Vector2i.ZERO,limit)
		area = Rect2i(origin,copied.size)
	if area.has_area():
		var rectangle := Rect2(area.position*TILE,area.size*TILE)
		var tint := UI.GOLD if walls.bounds.encloses(area) else Color.CORAL
		if ui.tool == "paste":
			_draw_paste_preview(area.position)
		overlay.draw_rect(rectangle,Color(tint,0.12 if ui.tool=="paste" else 0.21))
		overlay.draw_rect(rectangle,tint,false,width)
	elif valid and ((ground.at(hover)=="D" and (ui.object_mode or ui.brush==UI.WALL)) or not _can_paint_ground(hover,ui.brush)):
		overlay.draw_rect(Rect2(hover*TILE,Vector2.ONE*TILE).grow(-2),Color.CORAL,false,width*2)
	elif valid and ui.object_mode and not erasing and hover != spawn and not walls.has_wall(hover) and not Wiring.is_part(objects.get(hover,"")) and not Radio.is_radio(objects.get(hover,"")):
		overlay.draw_texture_rect(Props.icon(ui.brush),Rect2(hover*TILE,Vector2.ONE*TILE),false,Color(1,1,1,0.58))
	if ui.tool == "brush" and (ui.radio_mode or Radio.is_radio(objects.get(hover,""))):
		ui.radio.guide(overlay,objects,edit_rules,hover,walls.bounds,width)
		return
	if valid and ui.tool != "paste" and objects.has(hover):
		var key: String = objects[hover]
		if Wiring.is_terminal(key,1) or Wiring.is_terminal(key,2):
			var color := UI.GOLD if key.ends_with("1") else Color("#7ee7ff")
			for loc: Vector2i in objects:
				if Wiring.is_terminal(objects[loc],int(key.right(1))) or Wiring.is_part(objects[loc]):
					var ch := int(key.right(1))
					if Wiring.is_part(objects[loc]) and not edit_rules.wired(ch):
						continue
					if (edit_rules.wired(ch) or edit_rules.has_radio()) and (edit_rules.network_at(hover,ch)<0 or edit_rules.network_at(loc,ch)!=edit_rules.network_at(hover,ch)):
						continue
					overlay.draw_rect(Rect2(loc*TILE,Vector2.ONE*TILE).grow(-4),color,false,width)


func _draw_wire_tools(width: float) -> void:
	var tint := Wiring.color(ui.wire_channel)
	var net := edit_rules.network_at(hover,ui.wire_channel)
	for loc in Wiring.endpoints(objects,ui.wire_channel,edit_rules):
		var center := Vector2(loc*TILE)+Vector2.ONE*TILE*0.5
		var on_net := net >= 0 and edit_rules.network_at(loc,ui.wire_channel)==net
		var warning := (edit_rules.wired(ui.wire_channel) or edit_rules.has_radio()) and not edit_rules.radio_linked(loc) and edit_rules.distance_at(loc,ui.wire_channel)<0
		if Wiring.is_part(objects[loc]):
			var component := edit_rules.logic_at(loc)
			warning = not component.get("error","").is_empty()
		var color := Color("#ff5c54") if warning else tint
		var radius := 34.0 if warning or on_net else 30.0
		if on_net or warning:
			overlay.draw_arc(center,radius,0,TAU,32,Color("#222829"),width*2.1,true)
			overlay.draw_arc(center,radius,0,TAU,32,color,width*1.25,true)
		else:
			overlay.draw_circle(center+Vector2(24,-23),8,Color("#222829"))
			overlay.draw_circle(center+Vector2(24,-23),5,color)
	if not walls.bounds.has_point(hover):
		return
	var cursor := Vector2(hover*TILE)+Vector2.ONE*TILE*0.5
	if drag_tool == "wire":
		var points := PackedVector2Array()
		for at in Wiring.path(anchor,hover,true):
			points.append(Vector2(at*TILE)+Vector2.ONE*TILE*0.5)
		if points.size()>1:
			overlay.draw_polyline(points,Color("#17252acb"),14,true)
			overlay.draw_polyline(points,tint,8,true)
	overlay.draw_circle(cursor,11,Color("#10272e"))
	overlay.draw_circle(cursor,7,Color.CORAL if erasing else tint)
	overlay.draw_circle(cursor,3,Color.WHITE)


func _draw_paste_preview(origin: Vector2i) -> void:
	# 使用小图预览各层内容，避免悬停时重建真实地图与机关。
	var links := {}
	for item: Array in copied.cells:
		var pos: Vector2i = origin + item[0]
		if walls.bounds.has_point(pos):
			var state := _merged(item,pos)
			if not state.is_empty() and state[3] != 0:
				links[pos] = state[3]
	for item: Array in copied.cells:
		var dst: Vector2i = origin + item[0]
		if not walls.bounds.has_point(dst):
			continue
		var rect := Rect2(dst*TILE,Vector2.ONE*TILE)
		var merged := _merged(item,dst)
		if merged.is_empty():
			overlay.draw_rect(rect,Color("#f746324d"))
			overlay.draw_rect(rect.grow(-2),Color.CORAL,false,3)
			continue
		overlay.draw_texture_rect(tile_icons[merged[0]],rect,false,Color(1,1,1,0.9))
		if links.has(dst):
			Wiring.draw_mini(overlay,rect,links[dst],links,dst)
		if dst == spawn:
			_badge(dst,"spawn")
		elif merged[1]:
			overlay.draw_texture_rect_region(walls.atlas.get_texture(),rect,Walls.Masonry.region(0),Color(1,1,1,0.9))
		elif merged[2] != "":
			overlay.draw_texture_rect(Props.icon(merged[2]),rect,false,Color(1,1,1,0.95))


func _badge(loc: Vector2i, key: String) -> void:
	var center := Vector2(loc*TILE)+Vector2(40,38)
	overlay.draw_circle(center,27,Color("#152923dd"))
	overlay.draw_texture_rect(Props.icon(key),Rect2(center-Vector2(24,24),Vector2(48,48)),false)


func _page(kind: String) -> void:
	_release()
	dialog.show_page(kind,_snapshot(),store,examples,rules.steps,example >= 0 and example+1 < examples.size())


func _request_map(data: Dictionary,index: int,edit: bool) -> void:
	if dirty:
		if not _flush():
			_page("error")
			return
		pending = {"data":data,"index":index,"edit":edit}
		_page("switch")
		return
	_load_map(data,index,edit)


func _command(action: String) -> void:
	match action:
		"party":
			if not editing and not rules.won:
				_release()
				squad.show_party(dialog,party,slot_index)
		"party_default":
			squad.defaults()
		"party_save":
			if not store.save_party(squad.pending,Cast.CARDS.keys()):
				squad.note.text = "编队未保存，"+store.error
				return
			party.assign(squad.pending)
			dialog.hide()
			_select_slot(slot_index)
		"slot_0","slot_1","slot_2","slot_3":
			_select_slot(int(action.right(1)))
		"radio":
			if editing:
				_release()
				ui.choose("box" if ui.radio_mode and ui.tool=="brush" else ui.radio.selected)
				_refresh()
		"logic","reverse_part","parts_exit":
			if not editing:
				return
			_release()
			if action == "reverse_part":
				var suffix := "_b" if ui.part_key.ends_with("_g") else "_g"
				ui.choose(ui.part_key.get_slice("_",0)+suffix)
			elif action == "parts_exit" or (ui.tool == "brush" and ui.part_mode):
				ui.choose("box")
			else:
				ui.choose(ui.part_key)
			_refresh()
		"wire","wire1","wire2","autowire","unwire":
			if editing:
				_wiring_action(action)
		"plans","file_plan":
			_release()
			dialog.show_plans(shelf,plan_examples,copied,action=="file_plan")
		"new_selection":
			dialog.hide()
			_command("select")
		"paste":
			if copied.is_empty():
				ui.report("请先框选一片建筑，或从图纸库选择样板。")
				return
			dialog.hide()
			_release()
			ui.set_tool("paste")
			_update_stamp()
		"rotate","ccw","flip_h","flip_v","reset_stamp","paste_layer":
			if not editing or ui.tool != "paste":
				return
			if action == "paste_layer":
				paste_layer = ((paste_layer+1) % Stamp.MODES.size()) as Stamp.Layer
			elif action == "reset_stamp":
				copied = original_stamp.duplicate(true)
			else:
				copied = Layout.transformed(copied,action)
			_update_stamp()
		"library","help","wiring_help","logic_help","radio_help","save","new","share","import","resize":
			_page(action)
		"close":
			dialog.hide()
		"accept":
			_load_map(pending.data,pending.index,pending.edit)
			pending.clear()
		"template":
			_request_map(sample,-1,true)
		"apply_size":
			_apply_size()
		"create":
			var title := dialog.field.text.strip_edges()
			if title.is_empty():
				dialog.message.text = "请先填写地图名称。"
				return
			dialog.cols.apply()
			dialog.rows.apply()
			var size := Vector2i(int(dialog.cols.value),int(dialog.rows.value))
			var lines := PackedStringArray()
			for y in size.y:
				lines.append("g".repeat(size.x))
			_request_map({"name":title,"rows":lines,"walls":[],"spawn":size/2,"objects":{}},-1,true)
		"write":
			_save()
		"copycode":
			if not dialog.field.text.is_empty():
				DisplayServer.clipboard_set(dialog.field.text)
				dialog.message.text = "分享码已复制，可在另一台电脑的地图册中导入。"
		"readcode":
			var data := store.decode(dialog.field.text)
			if data.is_empty():
				dialog.message.text = store.error
			else:
				_request_map(data,-1,true)
		"layer":
			_release()
			ui.choose("g" if ui.object_mode else "box")
			ui.set_tool("brush")
			_refresh()
		"brush","rect","select","fill":
			_release()
			if (action in ["fill","rect"] and ui.object_mode) or (action == "fill" and ui.brush == UI.WALL):
				ui.choose("g")
			ui.set_tool(action)
			_refresh()
		"redo":
			_history(true)
		"backstep":
			_backstep()
		"retry":
			dialog.hide()
			_switch(false)
		"edit":
			dialog.hide()
			if not editing:
				_change_mode()
		"next":
			if example >= 0 and example+1 < examples.size():
				_request_map(examples[example+1],example+1,false)
		"discard":
			draft_pending = false
			super._leave()
		_:
			var i := int(action.right(1))
			if action.begins_with("write_plan"):
				_save_plan(i)
			elif action.begins_with("sample_plan") or action.begins_with("use_plan"):
				var preset := action.begins_with("sample_plan")
				var data: Dictionary = plan_examples[i].duplicate(true) if preset else shelf.load_slot(i)
				if data.is_empty():
					dialog.message.text = shelf.error
					return
				var center: Vector2i = (ground.dimensions()-data.size)/2
				_begin_stamp(data,center.max(Vector2i.ZERO))
				if not preset and shelf.recovered:
					ui.report("已从备份恢复这张图纸。")
			elif action.begins_with("demo"):
				var demo := action.trim_prefix("demo").to_int()
				if demo >= 0 and demo < examples.size():
					_request_map(examples[demo],demo,false)
			elif action.begins_with("slot"):
				dialog.select_slot(i)
			elif action.begins_with("open"):
				var data := store.load_slot(i)
				if data.is_empty():
					dialog.message.text = store.error
				else:
					if i > 0:
						dialog.default_slot = i
					var recovered := store.recovered
					_request_map(data,-1,true)
					if recovered:
						ui.report("已从上一份有效备份恢复地图。",5)


func _apply_size() -> void:
	dialog.cols.apply()
	dialog.rows.apply()
	var size := Vector2i(int(dialog.cols.value),int(dialog.rows.value))
	var current := ground.dimensions()
	if current == size:
		dialog.hide()
		return
	var fixed := dialog.alignment_point
	var next := Layout.resized(_snapshot(),size,fixed)
	if next.is_empty():
		dialog.message.text = "这个范围会裁掉出生点。请改选固定位置，或先移动出生点。"
		dialog.crop_request = Rect2i()
		return
	var request := Rect2i(fixed,size)
	if (size.x < current.x or size.y < current.y) and dialog.crop_request != request:
		var loss: int = walls.blocks.size() + objects.size() - next.walls.size() - next.objects.size()
		var lost_wires: int = wires.size()-next.wires.size()
		dialog.message.text = "裁去 %d 列、%d 行，移除 %d 个墙块或物件、%d 格导线。再次点击确认。" % [
			maxi(0,current.x-size.x),maxi(0,current.y-size.y),loss,lost_wires]
		dialog.crop_request = request
		return
	_remember()
	_apply_layout(next)
	props.sync(objects,null,true)
	dialog.hide()
	ui.set_tool("brush")
	_changed()
	ui.report("地图已调整为 %d 列 × %d 行    Ctrl+Z 撤销" % [size.x,size.y])


func _save_plan(slot: int) -> void:
	var title := dialog.field.text.strip_edges()
	if title.is_empty():
		dialog.message.text = "请先填写图纸名。"
		return
	if shelf.has_slot(slot) and dialog.confirmed != slot:
		dialog.confirmed = slot
		dialog.message.text = "再次点击 %02d 将覆盖该位置原有的图纸。" % slot
		return
	if not shelf.save_slot(slot,title,copied):
		dialog.message.text = shelf.error
		return
	copied.name = title
	original_stamp.name = title
	dialog.hide()
	ui.report("图纸 %02d    %s 已保存，可跨地图使用。" % [slot,title])


func _save() -> void:
	var data := _snapshot()
	var slot := dialog.default_slot
	data.name = dialog.field.text.strip_edges()
	data.hint = dialog.clue.text.strip_edges()
	if store.encode(data).is_empty():
		dialog.message.text = store.error
		return
	if store.has_slot(slot) and dialog.confirmed != slot:
		dialog.message.text = "存档 %02d 已有作品，再按一次保存将覆盖它。" % slot
		dialog.confirmed = slot
		return
	if not store.save_slot(slot,data):
		dialog.message.text = store.error
		return
	map_title = data.name
	if source_example >= 0:
		source_example = -1
		example = -1
	clue = data.hint
	dirty = false
	draft_pending = false
	save_timer.stop()
	_update_title()
	dialog.hide()
	ui.report("已保存到本地存档 %02d    %s" % [slot,map_title])


func _leave() -> void:
	if _flush():
		super._leave()
	else:
		_page("error")


func _exit_tree() -> void:
	if draft_pending:
		_flush()
