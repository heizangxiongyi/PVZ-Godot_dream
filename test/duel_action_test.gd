extends SceneTree
# godot --headless --fixed-fps 30 --script res://test/duel_action_test.gd
const Rules := preload("res://scripts/plant_walk/duel_rules.gd")
const P := Rules.Piece
const SRC := Vector2i(3, 3)
const X := Vector2i.RIGHT
var duel
var initial: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/plant_walk/lawn_duel.tscn")
	await scene_changed
	await process_frame
	duel = current_scene.get_node("DuelMatch")
	initial = duel.rules.board.duplicate(true)
	for kind in [P.CHOMPER, P.SQUASH, P.CHERRY, P.CAT, P.NUT]:
		await _check(kind, 1)
	await _check(P.CANNON, 5)
	await _check(P.CANNON, 5, P.CHOMPER)
	await _check(P.SQUASH, 1, 0, X, P.LEAF)
	await _check(P.SQUASH, 1, 0, Vector2i.UP, P.LEAF)
	await _check(P.MELON, 5)
	for kind in [P.MELON, P.SQUASH, P.CHERRY]:
		await _check(kind, 5, P.LEAF)
	for kind in [P.SQUASH, P.CHERRY]:
		await _check(kind, 5)
		await _check(kind, 2, 0, Vector2i.UP)
	print("DUEL_ACTIONS_DONE")
	current_scene.queue_free()
	await process_frame
	quit()


func _put(kind: int, side: int, cell: Vector2i) -> void:
	for piece in initial.values():
		if piece.kind == kind and piece.side == side:
			duel.rules.board[cell] = piece.duplicate()
			return
	assert(false, "对决场景缺少棋子")


func _check(kind: int, distance: int, guard := 0, direction := X, target := P.NUT) -> void:
	var g: Rules = duel.rules
	g.board.clear()
	var dest := SRC + direction * distance
	_put(P.SUN, 1, Vector2i.ZERO)
	_put(P.SUN, -1, Vector2i(11, 0))
	_put(kind, 1, SRC)
	if kind == P.MELON or (distance > 1 and kind in [P.CHERRY, P.SQUASH]):
		_put(P.LEAF, 1, SRC + direction)
	if kind != P.CHERRY or distance == 1:
		_put(P.CHOMPER if guard == P.CHOMPER else target, -1, dest)
	if guard == P.LEAF:
		_put(P.LEAF, -1, dest + Vector2i.UP)
	duel._sync()
	var actor: Node2D = duel.actors[g.board[SRC].id]
	var original := actor.transform
	var before := g.board.duplicate(true)
	duel.selected = SRC
	duel.moves = g.moves_from(SRC)
	assert(duel.moves.has(dest))
	var jumping: bool = duel.moves[dest] in [Rules.Action.JUMP, Rules.Action.JUMP_TAKE]
	var shadow: Sprite2D = actor.get_node("Shadow")
	var shadow_visible := shadow.visible
	await duel._act(dest)
	assert(not duel.busy)
	if jumping:
		assert(shadow.visible == shadow_visible)
		var leaf = duel.actors[g.board[SRC + direction].id]
		assert(leaf.z_index == 0 and not leaf.is_activate_umbrella)
	if guard == 0:
		assert(g.ply == 1 and g.turn == -1)
		if kind == P.CAT:
			assert(g.board[dest].hp == 50)
		if jumping or kind == P.SQUASH:
			assert(g.board[dest].kind == kind)
		duel._undo()
	assert(g.ply == 0 and g.turn == 1 and g.history.is_empty() and g.board == before)
	assert(actor.visible and actor.transform.is_equal_approx(original))
	for piece in g.board.values():
		var node: Node2D = duel.actors[piece.id]
		assert(node.visible)
		if node.has_node("AnimationTree"):
			assert(node.get_node("AnimationTree").active)
