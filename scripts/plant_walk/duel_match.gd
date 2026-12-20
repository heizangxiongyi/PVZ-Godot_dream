extends Node2D
## 本地双人对弈。棋子节点只负责表现，规则和生命值由 DuelRules 管理。
const Rules := preload("res://scripts/plant_walk/duel_rules.gd")
const A := Rules.Action
const P := Rules.Piece
const TILE := 80
const GOLD := Color("#ffbe43")
const VIOLET := Color("#c298ff")
const RED := Color("#f73b5c")
const GREEN := Color(0.34, 0.9, 0.24)
const SHOTS := {
	A.DIRECT: preload("res://assets/reanim/椰子加农炮/ball_classic.png"),
	A.LOB: preload("res://assets/reanim/Melonpult_melon.png"),
	A.SPIKE: preload("res://assets/reanim/Cattail_spike.png")
}
const HELP := """双方轮流行动，击破对方的向日葵获胜。每株植物有 100 点生命。
点己方棋子，再点圆点移动、菱形跳跃或红框攻击。右键取消。

向日葵　上下左右走一格，只能走空格。
大嘴花　八方向走一格，可吃子，能吞下正面椰子炮弹。
猫尾草　上下左右走一空格，可射击周围 5×5 内的敌人，每刺扣 50。
坚果　　向前走一格，可吃子。完全过河后还可上下走，不能后退。
窝瓜　　上下左右走一格，可吃子，也能借伞跳跃吃子。
樱桃　　上下左右走一空格，可跳空格。点红框自爆，消灭周围 3×3 敌人。
保护伞　沿直线走任意空格，保护周围 3×3，挡西瓜、弹回敌方跳跃。
椰子炮　直射前方第一枚棋子，友军挡炮。西瓜投手须隔一子打第二枚。
两种炮都可沿直线走空格，不能越子移动，水中不能开炮。

窝瓜和樱桃可越过上下左右紧邻的己方保护伞，沿该方向跳至任意合法格。
炮弹被吞、被挡或跳跃被弹回时不换手。除猫尾草外，命中直接消灭。
向日葵、大嘴花、猫尾草平时限本岸。对方仅剩主帅时己方可过河。
场上剩余 10 子及以下时双方解封。最近 60 手同一局面第三次出现判和。"""

var rules := Rules.new()
var actors: Array[Node2D] = []
var offsets: Array[Vector2] = []
var selected := Rules.NONE
var moves := {}
var busy := false
var status := Label.new()
var hint := Label.new()
var undo_button := Button.new()
var restart := Button.new()
var help := AcceptDialog.new()
var outcome := ConfirmationDialog.new()
var fx := Node2D.new()
var attack := -1
var start := Vector2.ZERO
var finish := Vector2.ZERO
var guard_cell := Rules.NONE
var progress := 0.0
var moving: Node2D
var moving_origin: Vector2
var moving_id := -1
var last := Rules.NONE
@onready var frame: Node2D = $"../SelectionFrame"
@onready var bars: Node2D = $"../PlantBars"


func _ready() -> void:
	for node: Node2D in $"../WallNuts".get_children() + $"../SidePlants".get_children():
		var cell := Vector2i((node.position / TILE).floor())
		rules.put(cell, node.get("plant_type"), Rules.LEFT if cell.x < 6 else Rules.RIGHT, actors.size())
		actors.append(node)
		offsets.append(node.position - Vector2(cell * TILE))
	fx.z_index = 20
	add_child(fx)
	fx.draw.connect(_draw_effect)
	bars.draw.connect(_draw_bars)
	_build_hud()
	_sync()


func _build_hud() -> void:
	var hud := HBoxContainer.new()
	$"../Interface".add_child(hud)
	hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud.offset_left = 18
	hud.offset_right = -175
	hud.offset_top = 14
	hud.offset_bottom = 49
	hud.add_theme_constant_override("separation", 10)
	hud.add_child(status)
	status.add_theme_font_size_override("font_size", 18)
	status.custom_minimum_size.x = 165
	hud.add_child(hint)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hint.add_theme_color_override("font_color", Color("#fff0cf"))
	var guide := Button.new()
	for button in [undo_button, restart, guide]:
		hud.add_child(button)
		button.custom_minimum_size.x = 76
		button.focus_mode = Control.FOCUS_NONE
	undo_button.text = "悔棋"
	undo_button.pressed.connect(_undo)
	restart.text = "重开"
	restart.pressed.connect(func(): get_tree().reload_current_scene())
	guide.text = "规则"
	help.title = "草坪对决 · 双人规则"
	help.dialog_text = HELP
	help.ok_button_text = "返回棋盘"
	add_child(help)
	guide.pressed.connect(func(): help.popup_centered())
	outcome.title = "对局结束"
	outcome.ok_button_text = "再来一局"
	outcome.cancel_button_text = "查看棋盘"
	outcome.confirmed.connect(func(): get_tree().reload_current_scene())
	add_child(outcome)


func _sync(message := "") -> void:
	for actor in actors:
		actor.hide()
	for cell in rules.board:
		var id: int = rules.board[cell].id
		actors[id].position = Vector2(cell * TILE) + offsets[id]
		actors[id].show()
	bars.queue_redraw()
	undo_button.disabled = rules.history.is_empty()
	restart.disabled = false
	var side := rules.turn
	status.modulate = GOLD if side == Rules.LEFT else VIOLET
	var title := "左方" if side == Rules.LEFT else "右方"
	status.text = "第 %d 手 · %s行动" % [rules.ply + 1, title]
	if rules.result != 0:
		status.text = "和棋" if rules.result == Rules.DRAW else title + "获胜！"
		message = "三次重复局面" if rules.result == Rules.DRAW else "对方向日葵已被击破"
		outcome.dialog_text = "%s　·　共 %d 手\n%s" % [status.text, rules.ply, message]
		outcome.popup_centered(Vector2i(340, 154))
	elif message.is_empty():
		if rules.board.size() <= 10:
			message = "全线解封 · 双方均可过河"
		elif rules.free_roam(side):
			message = "对方仅剩向日葵 · 己方可过河"
		else:
			message = "点击己方植物，击破对方的向日葵"
	hint.text = message
	queue_redraw()


func _reset_selection() -> void:
	selected = Rules.NONE
	moves = {}
	frame.hide()
	queue_redraw()


func _undo() -> void:
	if busy or rules.history.is_empty():
		return
	_reset_selection()
	rules.undo()
	last = Rules.NONE
	_sync("已撤销上一步")


func _unhandled_input(event: InputEvent) -> void:
	if busy or rules.result != 0 or not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		return
	get_viewport().set_input_as_handled()
	var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	var cell := Vector2i((point / TILE).floor())
	if event.button_index == MOUSE_BUTTON_LEFT and moves.has(cell):
		_act(cell)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT or cell == selected or not rules.board.has(cell) or rules.board[cell].side != rules.turn:
		_reset_selection()
		_sync()
		return
	selected = cell
	moves = rules.moves_from(cell)
	frame.select_cell(Vector2(cell * TILE), TILE, rules.turn == Rules.RIGHT)
	var name_text: String = Rules.NAMES[rules.board[cell].kind]
	hint.text = name_text + (" · 暂无合法行动" if moves.is_empty() else " · 圆点移动   菱形跳跃   红框攻击")
	queue_redraw()


func _center(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2.ONE * TILE * 0.5


func _draw() -> void:
	if last != Rules.NONE:
		draw_rect(Rect2(Vector2(last * TILE), Vector2.ONE * TILE), Color(1, 0.85, 0.38, 0.2))
	var tint := GOLD if rules.turn == Rules.LEFT else VIOLET
	for cell in moves:
		var pos := _center(cell)
		var kind: int = moves[cell]
		if kind == A.MOVE:
			draw_circle(pos, 9, Color("#172622"), true, -1, true)
			draw_circle(pos, 6.5, tint, true, -1, true)
		elif kind == A.JUMP:
			var diamond := PackedVector2Array([pos + Vector2.UP*12, pos + Vector2.RIGHT*12, pos + Vector2.DOWN*12, pos + Vector2.LEFT*12, pos + Vector2.UP*12])
			draw_colored_polygon(diamond.slice(0, 4), tint)
			draw_polyline(diamond, Color("#172622"), 2, true)
		else:
			var box := Rect2(pos - Vector2(37,37), Vector2(74,74))
			draw_rect(box, Color(1, 0.08, 0.14, 0.32))
			draw_rect(box, Color("#7c1927"), false, 6)
			draw_rect(box, Color("#ff5263"), false, 3)


func _draw_bars() -> void:
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color(0.035, 0.09, 0.15, 0.92)
	outline.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(2)
	for cell in rules.board:
		var piece: Dictionary = rules.board[cell]
		var pos := _center(cell) - Vector2(24,40)
		if piece.id == moving_id:
			pos += moving.position - moving_origin
		var rect := Rect2(pos, Vector2(48,4))
		bars.draw_style_box(outline, rect.grow(1.25))
		fill.bg_color = GREEN if piece.side == Rules.LEFT else RED
		rect.size.x *= piece.hp / 100.0
		bars.draw_style_box(fill, rect)


func _act(dest: Vector2i) -> void:
	var src := selected
	attack = moves[dest]
	guard_cell = rules.guard(dest, attack)
	start = _center(src)
	finish = _center(dest)
	busy = true
	restart.disabled = true
	undo_button.disabled = true
	_reset_selection()
	var duration := 0.38
	if attack in [A.MOVE, A.TAKE, A.JUMP, A.JUMP_TAKE]:
		moving_id = rules.board[src].id
		moving = actors[moving_id]
		moving_origin = moving.position
		moving.z_index = 5
		duration = 0.42 if attack in [A.JUMP, A.JUMP_TAKE] else clampf(start.distance_to(finish)/1200.0, 0.16, 0.45)
	elif attack == A.BOMB:
		finish = start
		duration = 0.46
	elif attack == A.SPIKE:
		duration = 0.24
	var tween := create_tween()
	tween.tween_method(_animate, 0.0, 1.0, duration)
	await tween.finished
	if moving_id >= 0:
		moving.z_index = 0
		moving_id = -1
	var prior_count := rules.board.size()
	var message := ""
	if guard_cell != Rules.NONE:
		message = "大嘴花吞下炮弹，本方继续行动" if attack == A.DIRECT else "保护伞拦截，本方继续行动"
	elif rules.play(src, dest):
		last = src if attack == A.BOMB else dest
		if prior_count > 10 and rules.board.size() <= 10:
			message = "全线解封 · 双方均可过河"
		elif rules.board.size() > 10 and rules.free_roam(-rules.turn):
			message = "残局追杀 · 进攻方可过河"
		elif attack == A.SPIKE and rules.board.has(dest):
			message = "猫尾草命中 · 目标剩余 50 点生命"
	attack = -1
	fx.queue_redraw()
	busy = false
	_sync(message)


func _animate(t: float) -> void:
	progress = t
	if moving_id >= 0:
		var jumping := attack in [A.JUMP, A.JUMP_TAKE]
		var u := 1.0 - absf(2.0*t - 1.0) if guard_cell != Rules.NONE else t
		moving.position = moving_origin + (finish-start) * smoothstep(0, 1, u)
		if jumping:
			moving.position.y -= sin(PI*u)*52.0
		bars.queue_redraw()
	fx.queue_redraw()


func _draw_effect() -> void:
	if attack < 0:
		return
	if SHOTS.has(attack):
		var u := minf(progress / 0.85, 1.0)
		var pos := start.lerp(finish, u)
		var radius := 18.0
		var angle := TAU*u
		if attack == A.LOB:
			pos.y -= sin(PI*u)*86.0
		elif attack == A.SPIKE:
			radius = 12.0
			angle = (finish-start).angle()
		fx.draw_set_transform(pos, angle)
		fx.draw_texture_rect(SHOTS[attack], Rect2(-radius,-radius,radius*2,radius*2), false)
		fx.draw_set_transform_matrix(Transform2D.IDENTITY)
	if attack == A.BOMB:
		var blast := Rect2(start-Vector2(120,120),Vector2(240,240)).intersection(Rect2(0,0,960,560))
		fx.draw_rect(blast, Color(1,0.28,0.05,sin(PI*progress)*0.5))
		fx.draw_circle(start, progress*106, Color(1,0.87,0.36,1-progress), false, 9, true)
	if guard_cell != Rules.NONE and progress >= 0.4:
		fx.draw_circle(_center(guard_cell), 42, Color("#acff70"), false, 5, true)
		fx.draw_circle(finish, 32, Color(0.6,1,0.5,0.45))
