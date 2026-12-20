extends SceneTree
# godot --headless --script res://test/duel_rules_test.gd
const Rules := preload("res://scripts/plant_walk/duel_rules.gd")
const P := Rules.Piece
const A := Rules.Action
const X := Vector2i.RIGHT
const Y := Vector2i.DOWN
const C := Vector2i(4, 3)


func _position(kind: int):
	var g := Rules.new()
	g.put(Vector2i(0, 0), P.SUN, 1, 0)
	g.put(Vector2i(11, 6), P.SUN, -1, 1)
	g.put(C, kind, 1, 2)
	return g


func _initialize() -> void:
	_test_banks()
	_test_shots()
	_test_leaf()
	_test_damage()
	_test_repetition()
	print("DUEL_RULES_DONE")
	quit()


func _test_banks() -> void:
	var g = _position(P.CHOMPER)
	for i in 8:
		g.put(Vector2i(i, 1), P.NUT, -1, i+3)
	assert(not g.free_roam(1))
	assert(not g.moves_from(C).has(C+X))
	assert(g.moves_from(C).has(C-X-Y))
	g.board[C].kind = P.SUN
	assert(not g.moves_from(C).has(C+X))
	g.put(C-Y, P.NUT, -1, 12)
	assert(not g.moves_from(C).has(C-Y))
	g.board[C].kind = P.CAT
	assert(not g.moves_from(C).has(C+X))
	g.board.erase(C-Y)
	g.board.erase(Vector2i(0,1))
	assert(g.free_roam(1) and g.moves_from(C).has(C+X))
	for i in 9:
		g.put(Vector2i(i,1), P.NUT, 1, i+3)
	assert(g.board.size()>10 and g.free_roam(1) and not g.free_roam(-1))
	g = _position(P.NUT)
	assert(g.moves_from(C).keys() == [C+X])
	assert(not g.play(C,C-X))
	g.put(C+2*X, P.NUT, 1, 3)
	assert(g.moves_from(C+2*X).size()==1)
	g.put(C+3*X, P.NUT, 1, 4)
	assert(g.moves_from(C+3*X).size()==3)
	g.turn = -1
	g.put(C-X, P.NUT, -1, 5)
	assert(g.moves_from(C-X).has(C-X-Y) and not g.moves_from(C-X).has(C))


func _test_shots() -> void:
	var g = _position(P.CANNON)
	g.put(C+3*X, P.CHOMPER, -1, 3)
	assert(g.moves_from(C)[C+3*X]==A.DIRECT)
	assert(not g.play(C,C+3*X) and g.turn==1 and g.history.is_empty())
	g.put(C+X, P.NUT, 1, 4)
	assert(not g.moves_from(C).has(C+3*X))
	g.board[C].kind = P.MELON
	assert(g.moves_from(C)[C+3*X]==A.LOB)
	g.put(C+3*X+Y, P.LEAF, -1, 5)
	assert(not g.play(C,C+3*X) and g.turn==1)
	g.board.erase(C+3*X+Y)
	assert(g.play(C,C+3*X) and not g.board.has(C+3*X) and g.board.has(C))
	g.undo()
	for kind in [P.MELON, P.CANNON]:
		g.put(C+X, kind, 1, 4)
		g.put(C+2*X, P.NUT, -1, 6)
		assert(not g.moves_from(C+X).has(C+2*X) and not g.moves_from(C+X).has(C+3*X))
	g.board.erase(C+X)
	g.board[C].kind = P.CANNON
	assert(g.play(C,C+2*X) and not g.board.has(C+2*X))


func _test_leaf() -> void:
	var g = _position(P.SQUASH)
	g.put(C+X, P.LEAF, -1, 3)
	assert(g.moves_from(C)[C+X] == A.TAKE)
	assert(g.play(C,C+X) and g.turn == -1 and g.board[C+X].kind == P.SQUASH)
	g.undo()
	assert(g.board[C+X].kind == P.LEAF and g.board[C].kind == P.SQUASH)
	g.board[C].kind = P.CHOMPER
	assert(g.play(C,C+X))
	g = _position(P.SQUASH)
	g.put(C+X, P.NUT, -1, 3)
	g.put(C+X+Y, P.LEAF, -1, 4)
	assert(g.play(C,C+X))
	g = _position(P.SQUASH)
	g.put(C+X, P.LEAF, 1, 3)
	g.put(C+2*X, P.NUT, 1, 4)
	g.put(C+4*X, P.NUT, -1, 5)
	assert(g.moves_from(C)[C+3*X] == A.JUMP)
	assert(g.moves_from(C)[C+4*X] == A.JUMP_TAKE)
	assert(g.moves_from(C).has(C+5*X))
	assert(not g.moves_from(C+X).has(C+3*X))
	g.put(C+4*X+Y, P.LEAF, -1, 6)
	assert(not g.play(C,C+3*X) and not g.play(C,C+4*X))
	g.put(C+4*X, P.LEAF, -1, 5)
	g.board.erase(C+4*X+Y)
	assert(not g.play(C,C+4*X) and g.turn == 1 and g.history.is_empty())
	g.board[C].kind = P.CHERRY
	assert(not g.moves_from(C).has(C+4*X))
	assert(g.play(C,C+6*X) and g.board[C+6*X].kind == P.CHERRY)


func _test_damage() -> void:
	var g = _position(P.CAT)
	g.put(C+2*X+2*Y, P.NUT, -1, 3)
	assert(g.play(C,C+2*X+2*Y) and g.board[C+2*X+2*Y].hp == 50)
	assert(g.play(Vector2i(11,6), Vector2i(11,5)))
	assert(g.play(C,C+2*X+2*Y) and not g.board.has(C+2*X+2*Y))
	g.undo()
	assert(g.board[C+2*X+2*Y].hp == 50)
	g = _position(P.CHERRY)
	g.board.erase(Vector2i(11,6))
	g.put(C+X, P.SUN, -1, 1)
	g.put(C+Y, P.NUT, -1, 3)
	g.put(C-X, P.NUT, 1, 4)
	assert(g.play(C,C+Y) and g.result == 1 and g.board.size()==2)
	assert(g.board.has(C-X) and g.moves_from(C-X).is_empty())
	g.undo()
	assert(g.result==0 and g.board.size()==5 and g.turn==1)


func _test_repetition() -> void:
	var g = _position(P.LEAF)
	var king := Vector2i(11,6)
	for i in 2:
		assert(g.play(C,C+X))
		assert(g.play(king,king-X))
		assert(g.play(C+X,C))
		assert(g.play(king-X,king))
	assert(g.result==0)
	assert(g.play(C,C+X) and g.result==Rules.DRAW)
	g.undo()
	assert(g.result==0 and g.positions.size()==8)
