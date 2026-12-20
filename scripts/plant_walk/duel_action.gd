extends Node2D
## 一手棋的表现层。使用棋子已有的动画和发射点，棋局独立结算伤害。
signal impact
signal stepped
const Rules := preload("res://scripts/plant_walk/duel_rules.gd")
const A := Rules.Action
const P := Rules.Piece
# 与植物场景的 AnimationTree 播放倍率一致。
const BITE_SPEED := 1.5
const SQUASH_SPEED := 1.5
const SQUASH_RECOVERY := 0.48
const SPRING_CONTACT_DROP := 35.0
# 原版保护伞接球时会升至 101，空中的实体必须盖在伞面上。
const AIRBORNE_Z := 102
const MOVING_Z := 5
const CANNON_FPS := 24.0
const CANNON_DURATION := (86.0 - 42.0 + 192.0 - 149.0) / CANNON_FPS
const SHOTS := {
	A.DIRECT: preload("res://assets/reanim/椰子加农炮/ball_classic.png"),
	A.SPIKE: preload("res://assets/image/projectile/ProjectileCactus.png")
}

# 按时间采样原动画。update_only 跳过塔防关卡中的生成子弹、索敌和死亡回调。
class Pose:
	var player: AnimationPlayer
	var tree: AnimationTree
	var active: bool

	func _init(plant: Node2D, keep_idle := false) -> void:
		player = plant.get_node("AnimationPlayer")
		tree = plant.get_node("AnimationTree")
		active = tree.active
		if not keep_idle:
			tree.active = false

	func length(clip: StringName) -> float:
		return player.get_animation(clip).length

	func event_time(clip: StringName, event: StringName) -> float:
		var anim := player.get_animation(clip)
		for i in anim.get_track_count():
			if anim.track_get_type(i) == Animation.TYPE_METHOD:
				for k in anim.track_get_key_count(i):
					if anim.method_track_get_name(i, k) == event:
						return anim.track_get_key_time(i, k)
		return anim.length

	func sample(clip: StringName, seconds: float) -> void:
		if player.assigned_animation != clip:
			player.assigned_animation = clip
		player.seek(clampf(seconds, 0.0, length(clip)), true, true)

	func restore() -> void:
		player.stop(true)
		if tree.active != active:
			tree.active = active
		if active:
			tree.advance(0.0)


var actor: Node2D
var defender: Node2D
var pose: Pose
var defense: Pose
var action: int
var kind: int
var origin: Vector2
var delta_pos: Vector2
var target: Vector2
var muzzle: Vector2
var facing: Transform2D
var old_z: int
var guard_z: int
var duration := 0.0
var launch := 0.0
var hit := 0.0
var elapsed := 0.0
var contacted := false
var shot_visible := false
var clip: StringName
var look_time := 0.0
var fall_time := 0.0
var speed := 1.0
var cannon_running := false
var motion_start := 0.0
var melon: Bullet000ParabolaBase
var melon_body: Node2D
var melon_shadow: Sprite2D
var melon_impact: Vector2
# 原片第 3 帧完全展开，第 7 帧之后开始收伞。碎片提前一帧播完。
const CANOPY_OPEN := 0.25
const BLOCK_FRAGMENT_TIME := 0.30
const MELON_SETTLE := 0.05
var canopy_inset := Vector2.ZERO
var contact_progress := 1.0
var umbrella_start := 0.0
var bite_time := 0.0
var bite_end := 0.0
var ground_shadow: Node2D
var shadow_position: Vector2
var original_shadow: Sprite2D
var squash_body: Node2D
var ground_y: float
var spring: Plant038UmbrellaLeaf
var spring_time := 0.0
var sprung := false
var approach: Bullet000ParabolaBase.LawnArc
var flight_arc: Bullet000ParabolaBase.LawnArc
var return_arc: Bullet000ParabolaBase.LawnArc


func play(plant: Node2D, move: int, from: Vector2, to: Vector2, guard: Node2D, victim: Character000Base = null) -> void:
	actor = plant
	defender = guard
	action = move
	kind = actor.get("plant_type")
	facing = actor.transform
	old_z = actor.z_index
	origin = actor.position
	delta_pos = to - from
	target = to
	z_index = 20
	actor.z_index = MOVING_Z
	_prepare(victim)
	if spring:
		_prepare_spring()
	if defender != null:
		# 保护伞的动画树持续计时，撑伞动作只在待机更新后覆盖当帧姿态。
		defense = Pose.new(defender, action != A.DIRECT)
		if action == A.DIRECT:
			bite_time = defense.event_time(&"Chomper_bite", &"_eat_zombie")
			bite_end = hit + (defense.length(&"Chomper_bite") - bite_time) / BITE_SPEED
			duration = maxf(duration, _swallow_end(defense))
		else:
			var block_length := defense.length(&"Umbrellaleaf_block")
			if action == A.LOB:
				_prepare_canopy()
				# 同一帧还原待机姿态，不重启状态机。
				defense.restore()
				umbrella_start = hit - CANOPY_OPEN
			else:
				umbrella_start = maxf(0.0, hit - block_length * 0.5)
			duration = maxf(duration, umbrella_start + block_length)
		guard_z = defender.z_index
		defender.z_index = 8
	var tween := create_tween()
	tween.tween_method(_step, 0.0, duration, duration)
	await tween.finished
	if pose:
		pose.restore()
	if defense:
		defense.restore()
		defender.z_index = guard_z
	if action == A.DIRECT:
		var anim = actor.get_node("AnimComponent")
		anim.art.f = 0.0
		anim.art.queue_redraw()
		anim.set_process(cannon_running)
	if original_shadow:
		original_shadow.show()
	actor.transform = facing
	actor.z_index = old_z
	hide()


func _prepare(victim: Character000Base) -> void:
	if action == A.DIRECT:
		# 椰子大炮由 ArtRoot 按帧绘制。42 帧点火，56 帧出膛。
		var anim = actor.get_node("AnimComponent")
		cannon_running = anim.is_processing()
		anim.set_process(false)
		motion_start = anim.art.motion_frame
		launch = 14.0 / CANNON_FPS
	elif action == A.LOB or action == A.SPIKE:
		pose = Pose.new(actor)
		clip = &"MelonPult_shooting" if action == A.LOB else &"Cattail_shooting"
		speed = pose.tree.get("parameters/TimeScale/scale") * pose.tree.get("parameters/TimeScale 2/scale")
		launch = pose.event_time(clip, &"_shoot_bullet") / speed
		pose.sample(clip, launch * speed)
	if action == A.LOB or SHOTS.has(action):
		var marker: Node2D = actor.get_node("Body/BodyCorrect/Marker2D" if action == A.SPIKE else "Body/BodyCorrect/Marker2DBullet")
		muzzle = to_local(marker.global_position)
		if pose:
			pose.sample(clip, 0.0)
		var flight := muzzle.distance_to(target) / (660.0 if action == A.DIRECT else 300.0)
		if action == A.LOB:
			# 直接使用原弹体计算普通投射，不入树，避免触发塔防碰撞和伤害。
			melon = preload("res://scenes/bullet/bullet_012_melon.tscn").instantiate()
			melon.position = muzzle
			# 普通投射用受击框原点计算初始控制点，飞行时改用原版瞄准点。
			melon._set_normal_arc(to_local(victim.hurt_box_component.global_position))
			target = to_local(melon.get_aim_global_pos(victim))
			melon_body = melon.get_node("Body").duplicate()
			melon_shadow = melon.get_node("BulletShadow").duplicate()
			# 弹体和投影独立排序，投影仍在棋盘上、植物下。
			z_index = 0
			melon_body.z_index = AIRBORNE_Z
			melon_shadow.z_index = 0
			melon_shadow.position.y = to_local(victim.shadow.global_position).y
			for visual in [melon_body, melon_shadow]:
				visual.hide()
				add_child(visual)
			melon_impact = target
			flight = _melon_time_fraction(1.0) * melon.all_time
		hit = launch + flight
		duration = maxf(hit + 0.12, pose.length(clip) / speed if pose else CANNON_DURATION)
		return
	if action == A.BOMB:
		pose = Pose.new(actor)
		clip = &"CherryBomb_explode"
		hit = pose.event_time(clip, &"bomb_once")
		duration = hit + 0.34
		return
	if action == A.TAKE and kind == P.CHOMPER:
		pose = Pose.new(actor)
		clip = &"Chomper_bite"
		if delta_pos.x * actor.transform.x.x < 0:
			actor.transform = actor.transform.scaled_local(Vector2(-1, 1))
		speed = BITE_SPEED
		hit = pose.event_time(clip, &"_eat_zombie") / speed
		bite_end = pose.length(clip) / speed
		duration = _swallow_end(pose)
		return
	if spring or (kind == P.SQUASH and action == A.TAKE):
		# DuelMatch 在网格之后、植物之前绘制，阴影留在这层，不随棋子抬高层级。
		z_index = 0
		original_shadow = actor.get_node("Shadow")
		ground_shadow = original_shadow.duplicate()
		add_child(ground_shadow)
		ground_shadow.global_transform = original_shadow.global_transform
		shadow_position = ground_shadow.position
		original_shadow.hide()
	if kind == P.SQUASH and action in [A.TAKE, A.JUMP, A.JUMP_TAKE]:
		squash_body = actor.get_node("Body/BodyCorrect")
		ground_y = squash_body.position.y
		pose = Pose.new(actor)
		clip = &"Squash_lookleft" if delta_pos.x * actor.transform.x.x < 0 else &"Squash_lookright"
		speed = SQUASH_SPEED
		look_time = pose.length(clip) / speed
		launch = look_time + pose.event_time(&"Squash_jumpup", &"jump_up_start") / speed
		fall_time = look_time + pose.length(&"Squash_jumpup") / speed
		hit = fall_time + pose.event_time(&"Squash_jumpdown", &"squash_all_area_zombie") / speed
		duration = fall_time + pose.length(&"Squash_jumpdown") / speed + SQUASH_RECOVERY
		return
	hit = clampf(delta_pos.length()/1200.0, 0.16, 0.45)
	duration = hit


func _prepare_spring() -> void:
	# 用沿棋盘的路程作横轴、高度作纵轴，向上、向下跳也能共用西瓜弹道。
	var step := (to_local(spring.global_position) - origin).dot(delta_pos.normalized())
	var height := spring.global_position.y - spring.projectile_head_position().y
	var contact := Vector2(step, -height + SPRING_CONTACT_DROP)
	var landing := Vector2(delta_pos.length(), -height if defender else 0.0)
	approach = Bullet000ParabolaBase.LawnArc.new(Vector2.ZERO, contact, height + 12.0)
	# 从更低的伞面起弹，保持原来的弧顶和最终落点。
	flight_arc = Bullet000ParabolaBase.LawnArc.new(contact, landing,
		Bullet000ParabolaBase.LawnArc.RISE + SPRING_CONTACT_DROP)
	spring_time = launch + approach.duration
	var recovery := duration - hit
	var descent := hit - fall_time
	hit = spring_time + flight_arc.duration
	if kind == P.SQUASH:
		fall_time = hit - descent
	duration = hit + recovery
	if defender:
		return_arc = Bullet000ParabolaBase.LawnArc.new(landing, Vector2.ZERO)
		duration = hit + return_arc.duration


func _spring_jump(t: float) -> void:
	if kind == P.SQUASH:
		_squash(t)
	if t < launch:
		return
	if not sprung and t >= spring_time:
		sprung = true
		spring.activete_umbrella(true)
	var point: Vector2
	if t < spring_time:
		point = approach.sample(t - launch)
	elif return_arc and t >= hit:
		point = return_arc.sample(minf(t - hit, return_arc.duration))
	else:
		point = flight_arc.sample(minf(t - spring_time, flight_arc.duration))
	_place_on_arc(point)


func _place_on_arc(point: Vector2) -> void:
	var offset := delta_pos.normalized() * point.x
	ground_shadow.position = shadow_position + offset
	actor.position = origin + offset + Vector2.DOWN * point.y
	if squash_body:
		# 保留窝瓜原片的姿态和落地形变，高度只由抛物线控制。
		squash_body.position.y = ground_y


func _step(t: float) -> void:
	elapsed = t
	if action == A.LOB or SHOTS.has(action):
		_shoot(t)
	elif action == A.BOMB:
		pose.sample(clip, t)
	elif spring:
		_spring_jump(t)
	elif kind == P.CHOMPER and pose:
		if t < bite_end:
			pose.sample(clip, t * speed)
		else:
			_swallow(pose, t - bite_end)
		var travel := smoothstep(hit * 0.48, bite_end, t)
		actor.position = origin + delta_pos * travel
	elif kind == P.SQUASH and pose:
		_squash(t)
	else:
		var u := _travel(t)
		actor.position = origin + delta_pos * u
	if ground_shadow:
		# 樱桃和窝瓜共用离地判定，扣除跨行位移。窝瓜原片还包含身体起跳。
		var ground_offset := ground_shadow.position.y - shadow_position.y
		var lift := ground_offset - (actor.position.y - origin.y)
		if squash_body:
			lift += ground_y - squash_body.position.y
		actor.z_index = AIRBORNE_Z if lift > 0.0 else MOVING_Z
	if defense:
		_guard(t)
	if not contacted and t >= hit:
		contacted = true
		if not defender or action == A.LOB:
			_impact_effect()
		impact.emit()
	stepped.emit()
	queue_redraw()


func _travel(t: float) -> float:
	return smoothstep(launch, hit, t)


func _squash(t: float) -> void:
	if t < look_time:
		pose.sample(clip, t * speed)
	elif t < fall_time:
		pose.sample(&"Squash_jumpup", (t - look_time) * speed)
	else:
		var down := (t - fall_time) * speed
		if defender and t >= hit:
			down = lerpf((hit - fall_time) * speed, 0.25, smoothstep(hit, duration, t))
		elif not defender and t >= duration - SQUASH_RECOVERY:
			# 原版落地后消失。对决中保留压扁的停顿，再倒放第 7 至 3 帧回到站姿。
			var recovery := smoothstep(duration - SQUASH_RECOVERY, duration, t)
			down = lerpf(7.0 / 12.0, 3.0 / 12.0, recovery)
		pose.sample(&"Squash_jumpdown", down)
		# 复原时只倒放形变，不能把下落的高度轨道也反向播放。
		if not defender and t >= duration - SQUASH_RECOVERY:
			squash_body.position.y = ground_y
	if spring:
		return
	# 原版 BodyCorrect 已包含完整起落高度，棋子根节点和阴影只沿地面移动。
	var offset := delta_pos * _travel(t)
	actor.position = origin + offset
	ground_shadow.position = shadow_position + offset


func _melon_point(progress: float) -> Vector2:
	return muzzle.bezier_interpolate(melon.start_control_point,
		target + Bullet000ParabolaBase.NORMAL_END_OFFSET, target, progress)


func _prepare_canopy() -> void:
	# 按完全撑开的七片叶子的可见轮廓，寻找能容纳整颗西瓜的位置。
	defense.sample(&"Umbrellaleaf_block", CANOPY_OPEN)
	var leaves: Array[Sprite2D] = []
	for child in defender.get_node("Body/BodyCorrect").get_children():
		if child is Sprite2D and child.visible and child.name.begins_with("Umbrellaleaf_leaf"):
			leaves.append(child)
	# 给旋转中的瓜皮和叶缘留出 5 像素余量。
	var radius := (melon_body.get_node("BulletBody") as Sprite2D).get_rect().size.x * 0.5 + 5.0
	var center := to_local(defender.projectile_head_position())
	var upper_row := target.y < center.y
	# 先沿原弹道寻找。伞尖过窄时，仅在下降末段往伞内略收。
	var found := false
	for inset in range(0, 121, 4):
		for i in range(80, 201):
			var u := i / 200.0
			var point := _melon_point(u)
			if not upper_row and point.y < target.y - 55.0:
				continue
			var candidate := point.move_toward(center, inset)
			if _inside_canopy(leaves, candidate, radius):
				canopy_inset = candidate - point
				contact_progress = u
				melon_impact = candidate
				found = true
				break
		if found:
			break
	hit = launch + _melon_time_fraction(contact_progress) * melon.all_time + MELON_SETTLE


func _inside_canopy(leaves: Array[Sprite2D], center: Vector2, radius: float) -> bool:
	for j in 33:
		var p := center if j == 0 else center + Vector2.from_angle(TAU * j / 32.0) * radius
		var covered := false
		for leaf in leaves:
			var local := leaf.to_local(to_global(p))
			if leaf.get_rect().has_point(local) and leaf.is_pixel_opaque(local):
				covered = true
				break
		if not covered:
			return false
	return true


func _melon_time_fraction(progress: float) -> float:
	var lo := 0.0
	var hi := 1.0
	for i in 20:
		var mid := (lo + hi) * 0.5
		if melon.eased_time(mid) < progress:
			lo = mid
		else:
			hi = mid
	return hi


func _shoot(t: float) -> void:
	if action == A.DIRECT:
		var art = actor.get_node("Body/BodyCorrect/ArtRoot")
		# 保留后坐与抬头，跳过普通关卡的长时间休息。
		var frame := 42.0 + t * CANNON_FPS
		art.motion_frame = motion_start + t * CANNON_FPS
		art.f = frame if frame < 86.0 else frame + (149.0 - 86.0)
		if art.f >= 192.0:
			art.f = fmod(art.f - 192.0, 42.0)
		art.queue_redraw()
	else:
		pose.sample(clip, t * speed)
	shot_visible = t >= launch
	if action == A.LOB:
		melon_body.visible = shot_visible and t < hit
		melon_shadow.visible = melon_body.visible
		if melon_body.visible:
			var flight_time := t - launch
			var u := minf(contact_progress, melon.eased_time(flight_time / melon.all_time))
			melon_body.position = _melon_point(u) + canopy_inset * smoothstep(0.4, contact_progress, u)
			melon_body.rotation = delta_pos.angle() + TAU * flight_time / melon.rotation_period
			melon_shadow.position.x = melon_body.position.x


func _swallow_end(mouth: Pose) -> float:
	return bite_end + mouth.length(&"Chomper_chew") + mouth.length(&"Chomper_swallow")


func _swallow(mouth: Pose, t: float) -> void:
	var chew := mouth.length(&"Chomper_chew")
	if t < chew:
		mouth.sample(&"Chomper_chew", t)
	else:
		mouth.sample(&"Chomper_swallow", t - chew)


func _guard(t: float) -> void:
	if action == A.DIRECT and t >= bite_end:
		_swallow(defense, t - bite_end)
		return
	if action == A.DIRECT:
		var time := bite_time + (t - hit) * BITE_SPEED
		defense.sample(&"Chomper_bite", time)
	elif t >= umbrella_start:
		defense.sample(&"Umbrellaleaf_block", t - umbrella_start)


func _impact_effect() -> void:
	if action == A.DIRECT:
		var burst := AnimatedSprite2D.new()
		burst.sprite_frames = preload("res://assets/reanim/椰子加农炮/parts.tres")
		burst.scale = Vector2.ONE * 0.55
		burst.position = target + Vector2.DOWN * 10.0
		burst.offset.y = 417.0 / 2.0 - 293.0
		burst.z_index = 24
		get_parent().add_child(burst)
		burst.animation_finished.connect(burst.queue_free)
		burst.play(&"boom")
	elif action == A.LOB:
		# 只取现有弹体中的粒子，不把塔防碰撞和溅射组件放入棋盘。
		var fragments := melon.get_node("BulletEffect/AllParticles2D/GPUParticles2D") as GPUParticles2D
		if defender:
			fragments.speed_scale = fragments.lifetime / BLOCK_FRAGMENT_TIME
		fragments.owner = null
		fragments.get_parent().remove_child(fragments)
		fragments.position = melon_impact
		fragments.z_index = AIRBORNE_Z if defender else 24
		get_parent().add_child(fragments)
		fragments.finished.connect(fragments.queue_free)
		fragments.restart()
	elif action == A.BOMB:
		_explode()


func _explode() -> void:
	# 复用原粒子与爆炸字样，保留棋子内的原节点供悔棋后再次使用。
	var effect := actor.get_node("BombComponent/BombEffect").duplicate() as Node2D
	get_parent().add_child(effect)
	effect.position = actor.position + effect.position
	effect.z_index = 24
	effect.call("activate_bomb_effect")


func _exit_tree() -> void:
	if is_instance_valid(melon):
		melon.free()


func _draw() -> void:
	if not shot_visible or contacted or action == A.LOB:
		return
	var u := clampf((elapsed - launch) / (hit - launch), 0, 1)
	var pos := muzzle.lerp(target, u)
	var angle := TAU * (elapsed - launch) * signf(delta_pos.x) / 2.0
	var texture: Texture2D = SHOTS[action]
	var size := texture.get_size()
	if action == A.DIRECT:
		size *= 0.65
	elif action == A.SPIKE:
		angle = (target - muzzle).angle()
	draw_set_transform(pos, angle)
	draw_texture_rect(texture, Rect2(-size * 0.5, size), false)
