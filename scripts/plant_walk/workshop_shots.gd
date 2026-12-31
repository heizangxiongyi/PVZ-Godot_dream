extends Node2D
## 子弹完全由探路场景发射、移动和绘制。这里仅处理工坊格子对平射的阻挡。
const Cast := preload("res://scripts/plant_walk/workshop_cast.gd")
const Rules := preload("res://scripts/plant_walk/workshop_rules.gd")
var rules: Rules
var cast: Cast
var shots: Array[Dictionary] = []
var flash := 0.0


func setup(game: Rules, actors: Cast) -> void:
	rules = game
	cast = actors
	cast.child_entered_tree.connect(_track)
	process_physics_priority = 10
	z_index = 225


func clear() -> void:
	shots.clear()
	flash = 0.0
	queue_redraw()


func switch_in() -> void:
	flash = 0.34
	queue_redraw()


func _track(node: Node) -> void:
	if node is BulletLinear000Base and not node is Cast.CoconutBall:
		shots.append({"bullet":node,"from":_ground_point(node)})


func _ground_point(bullet: BulletLinear000Base) -> Vector2:
	# 枪口可以高于脚下所在行。猫尾草没有固定行，使用飞刺的实际位置。
	if bullet.lane < 0:
		return bullet.position
	return Vector2(bullet.position.x,(bullet.lane+0.5)*Cast.TILE_SIZE.y)


func _physics_process(_delta: float) -> void:
	if shots.is_empty() or not cast.enabled:
		return
	for i in range(shots.size()-1,-1,-1):
		var shot := shots[i]
		if not is_instance_valid(shot.bullet) or shot.bullet.is_queued_for_deletion():
			shots.remove_at(i)
			continue
		var bullet: BulletLinear000Base = shot.bullet
		var start: Vector2 = shot.from
		var end := _ground_point(bullet)
		var slices := maxi(1,ceili(start.distance_to(end)/4.0))
		shot.from = end
		for n in range(1,slices+1):
			var point := start.lerp(end,float(n)/slices)
			var cell := Vector2i((point/Vector2(Cast.TILE_SIZE)).floor())
			if not rules.blocks_shot(cell):
				continue
			if bullet is Bullet006PeaFire:
				rules.ignite(cell)
			bullet.position += point-end
			bullet.attack_once(null)
			if not bullet.is_queued_for_deletion():
				bullet.queue_free()
			shots.remove_at(i)
			break


func _process(delta: float) -> void:
	if flash > 0.0:
		flash = maxf(0.0,flash-delta)
		queue_redraw()


func _spark(loc: Vector2, size: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([loc+Vector2.UP*size,loc+Vector2(size*0.22,-size*0.22),
		loc+Vector2.RIGHT*size*0.75,loc+Vector2.ONE*size*0.22,loc+Vector2.DOWN*size,
		loc+Vector2(-size*0.22,size*0.22),loc+Vector2.LEFT*size*0.75,loc-Vector2.ONE*size*0.22]),color)


func _draw() -> void:
	if flash>0:
		var color := Color(Cast.CARDS[cast.active][3])
		var t := 1.0-flash/0.34
		var at := cast.anchor.position
		draw_set_transform(at,0,Vector2(1,0.36))
		draw_arc(Vector2.ZERO,30+37*t,0,TAU,42,Color(color,(1.0-t)*0.88),4.0,true)
		draw_set_transform(Vector2.ZERO)
		for j in 12:
			var loc := at + Vector2(sin(j*2.4)*(29+t*14),-t*(55+j*5))
			_spark(loc,7*(1-t)+1,Color(Color.WHITE if j%2 else color,1-t))
