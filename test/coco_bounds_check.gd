extends Node2D
func _ready():
	var ball = load("res://scenes/bullet/bullet_021_coconut.tscn").instantiate()
	add_child(ball)
	ball.position = Vector2(400,250)
	ball.attack_once(null)
	var frame = get_child(1).get_node("CoconutSpatterBounds")
	assert(frame.closed and frame.to_global(frame.points[0]).is_equal_approx(Vector2(285,135)))
	assert(frame.to_global(frame.points[2]).is_equal_approx(Vector2(515,365)))
	print("PASS bounds")
	await get_tree().create_timer(1.2).timeout
	assert(not is_instance_valid(frame))
	print("PASS cleanup")
	get_tree().quit()
