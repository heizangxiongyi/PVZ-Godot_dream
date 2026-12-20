extends RefCounted
## 棋盘使用 (列, 行)，坐标从零开始。阵营与所在格独立，过河不换阵营。
const LEFT := 1
const RIGHT := -1
const DRAW := 2
const BOARD := Rect2i(0, 0, 12, 7)
const NONE := Vector2i(-1, -1)
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
enum Piece { SUN = 2, CHERRY = 3, NUT = 4, CHOMPER = 7, SQUASH = 18, LEAF = 38, MELON = 40, CAT = 44, CANNON = 69 }
enum Action { MOVE, TAKE, JUMP, JUMP_TAKE, BOMB, SPIKE, DIRECT, LOB }
const NAMES := {2:"向日葵", 3:"樱桃炸弹", 4:"坚果", 7:"大嘴花", 18:"窝瓜", 38:"叶子保护伞", 40:"西瓜投手", 44:"猫尾草", 69:"椰子大炮"}

var board: Dictionary[Vector2i, Dictionary] = {}
var turn := LEFT
var result := 0
var ply := 0
var history: Array[Dictionary] = []
var positions: Array[String] = []


func put(cell: Vector2i, kind: int, side: int, id: int) -> void:
	board[cell] = {"kind":kind, "side":side, "hp":100, "id":id}


func free_roam(side: int) -> bool:
	if board.size() <= 10:
		return true
	for piece in board.values():
		if piece.side != side and piece.kind != Piece.SUN:
			return false
	return true


func _home(x: int, side: int) -> bool:
	return x < 5 if side == LEFT else x > 6


func _step(moves: Dictionary, dest: Vector2i, side: int, capture: bool, jump := false) -> void:
	if not BOARD.has_point(dest):
		return
	if not board.has(dest):
		moves[dest] = Action.JUMP if jump else Action.MOVE
	elif capture and board[dest].side != side:
		moves[dest] = Action.JUMP_TAKE if jump else Action.TAKE


func moves_from(src: Vector2i) -> Dictionary:
	var moves := {}
	if result != 0 or not board.has(src) or board[src].side != turn:
		return moves
	var kind: int = board[src].kind
	var forward := Vector2i(turn, 0)
	var restricted := kind in [Piece.SUN, Piece.CHOMPER, Piece.CAT] and not free_roam(turn)
	if kind == Piece.NUT:
		_step(moves, src + forward, turn, true)
		if _home(src.x, -turn):
			_step(moves, src + Vector2i.UP, turn, true)
			_step(moves, src + Vector2i.DOWN, turn, true)
		return moves
	if kind in [Piece.LEAF, Piece.CANNON, Piece.MELON]:
		for d: Vector2i in DIRECTIONS:
			var pos := src + d
			while BOARD.has_point(pos) and not board.has(pos):
				moves[pos] = Action.MOVE
				pos += d
			if kind == Piece.LEAF or d != forward or src.x in [5, 6]:
				continue
			if kind == Piece.MELON:
				pos += d
				while BOARD.has_point(pos) and not board.has(pos):
					pos += d
			if board.has(pos) and board[pos].side != turn:
				moves[pos] = Action.DIRECT if kind == Piece.CANNON else Action.LOB
		return moves
	for d: Vector2i in DIRECTIONS:
		var pos := src + d
		if restricted and not _home(pos.x, turn):
			continue
		_step(moves, pos, turn, kind in [Piece.SQUASH, Piece.CHOMPER])
		if kind not in [Piece.SQUASH, Piece.CHERRY] or not board.has(pos):
			continue
		if board[pos].kind == Piece.LEAF and board[pos].side == turn:
			pos += d
			while BOARD.has_point(pos):
				_step(moves, pos, turn, kind == Piece.SQUASH, true)
				pos += d
	if kind == Piece.CHOMPER:
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				var dest := src + Vector2i(dx, dy)
				if not restricted or _home(dest.x, turn):
					_step(moves, dest, turn, true)
	if kind in [Piece.CHERRY, Piece.CAT]:
		var radius := 1 if kind == Piece.CHERRY else 2
		for pos in board:
			if board[pos].side != turn and _distance(src, pos) <= radius:
				moves[pos] = Action.BOMB if kind == Piece.CHERRY else Action.SPIKE
	return moves


func _distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


func guard(dest: Vector2i, action: int) -> Vector2i:
	if action == Action.DIRECT and board[dest].kind == Piece.CHOMPER:
		return dest
	if action in [Action.LOB, Action.JUMP, Action.JUMP_TAKE]:
		for pos in board:
			if board[pos].side != turn and board[pos].kind == Piece.LEAF and _distance(pos, dest) <= 1:
				return pos
	return NONE


func play(src: Vector2i, dest: Vector2i) -> bool:
	var moves := moves_from(src)
	if not moves.has(dest) or guard(dest, moves[dest]) != NONE:
		return false
	history.append({"board":board.duplicate(true), "positions":positions.duplicate()})
	if history.size() > 50:
		history.pop_front()
	match moves[dest]:
		Action.BOMB:
			for pos in board.keys():
				if board[pos].side != turn and _distance(pos, src) <= 1:
					board.erase(pos)
			board.erase(src)
		Action.SPIKE:
			board[dest].hp -= 50
			if board[dest].hp <= 0:
				board.erase(dest)
		Action.DIRECT, Action.LOB:
			board.erase(dest)
		_:
			board[dest] = board[src]
			board.erase(src)
	ply += 1
	result = turn
	for piece in board.values():
		if piece.kind == Piece.SUN and piece.side == -turn:
			result = 0
			break
	if result == 0:
		turn = -turn
		var key := _position_key()
		positions.append(key)
		if positions.size() > 60:
			positions.pop_front()
		if positions.count(key) >= 3:
			result = DRAW
	return true


func _position_key() -> String:
	# 同类棋子互换不影响局面；阵营、剩余血量和轮到谁必须一致。
	var cells := PackedInt32Array()
	cells.resize(BOARD.size.x * BOARD.size.y)
	for pos in board:
		var p := board[pos]
		cells[pos.y * BOARD.size.x + pos.x] = p.side * (p.kind * 1000 + p.hp)
	return str(turn, cells)


func undo() -> void:
	if history.is_empty():
		return
	var snapshot: Dictionary = history.pop_back()
	board = snapshot.board
	positions = snapshot.positions
	ply -= 1
	turn = LEFT if ply % 2 == 0 else RIGHT
	result = 0
