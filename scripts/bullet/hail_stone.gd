extends Node2D
class_name HailStone

## 冰雹物理物体：从天而降→砸地面弹一下→有概率分裂成小冰雹→留在场地→过几秒消失
## 下落过程中碰到僵尸造成伤害+减速

@export var damage: float = 20.0
@export var time_be_decelerated: float = 3.0
@export var gravity: float = 800.0
@export var bounce_damping: float = 0.45
@export var min_bounce_speed: float = 40.0
@export var stay_time: float = 2.1  ## 落地后停留时间（缩短30%优化性能）
@export var fade_time: float = 1.0  ## 淡出时间

## 大冰雹的反弹系数（乘在 bounce_damping 之上，只对大冰雹生效）
## 首跳 0.75 折 → 0.3375，大冰雹砸下去很闷
## 第二跳起 1.1475 折 → 0.5164，不再继续打折
const HEAVY_FACTOR_FIRST: float = 0.75
const HEAVY_FACTOR_LATER: float = 1.1475

## 首弹高度（px）：1 级 → 12 级 线性下降，中间按风级插值
## 起因：发射面板是绕圆心旋转的，竖直落差在 25° 附近最大（5 级约 722px），
## 导致 3~5 级的冰雹弹得像"驼峰"（134/130/121），比 1 级还高，12 级却只有 28。
## 现在首弹不再由落地速度反推，而是直接给到目标高度，只保留「不超过落地速度」的物理约束。
## 普通冰雹：126 → 28（每级 -8.9）；大冰雹：70.9 → 15.9（每级 -5.0）
const BOUNCE_APEX_LEVEL1: float = 126.0
const BOUNCE_APEX_LEVEL12: float = 28.0
const BOUNCE_APEX_HEAVY_LEVEL1: float = 70.9
const BOUNCE_APEX_HEAVY_LEVEL12: float = 15.9
const BOUNCE_APEX_LEVEL_MIN: int = 1
const BOUNCE_APEX_LEVEL_MAX: int = 12

## 分裂概率（合计100%）
const SPLIT_CHANCE_NONE: float = 0.40    ## 40%不分裂
const SPLIT_CHANCE_2: float = 0.25       ## 25%分裂成2个3/4
const SPLIT_CHANCE_3: float = 0.20       ## 20%分裂成3个2/4
const SPLIT_CHANCE_4: float = 0.15       ## 15%分裂成4个1/4

## 不同尺寸的贴图
const TEXTURE_FULL = preload("res://assets/image/particles/hail_std.png")
const TEXTURE_3_4 = preload("res://assets/image/particles/hail_std_3_4.png")
const TEXTURE_2_4 = preload("res://assets/image/particles/hail_std_2_4.png")
const TEXTURE_1_4 = preload("res://assets/image/particles/hail_std_1_4.png")

var target_lane: int = 0
var ground_y: float = 0.0
var velocity: Vector2 = Vector2.ZERO
var gravity_dir: Vector2 = Vector2(0, 1)  ## 重力方向（默认竖直向下，可被风力系统设置为垂直于发射面板）
var wind_level: int = 0  ## 当前风力等级（0=无风，1~12级）
var wind_direction: int = 0  ## 风向（-1=左风，1=右风，0=无风）
var landed: bool = false
var stay_timer: float = 0.0
var current_roll_speed: float = 0.0  ## 当前滚动速度（落地后1秒内从0渐变到目标值）
var has_dealt_damage: bool = false  ## 防止重复伤害
var has_split: bool = false  ## 是否已经分裂过
var bounce_count: int = 0  ## 落地次数（用于递减分裂概率）
var is_child: bool = false  ## 是否是分裂出来的小冰雹
var child_size_type: String = ""  ## 小冰雹的尺寸类型（3_4/2_4/1_4）
var size_multiplier: float = 1.0  ## 大小倍率（1.0=普通，1.5=大冰雹，分裂时继承）
var fading: bool = false  ## 是否正在淡出（淡出期间继续移动和旋转）
var body: Sprite2D
var area: Area2D

func _ready() -> void:
	body = $Body
	area = $Area2D
	area.area_entered.connect(_on_area_entered)
	z_index = target_lane * 50 + 45
	## 如果是小冰雹，在_ready里设置贴图和属性
	if is_child and child_size_type != "":
		apply_child_size()

## 初始化冰雹
## target_y: 可选，指定落地y坐标；不传则用lane对应的地面线
func init_hail(lane: int, x: float, target_y: float = -1.0) -> void:
	target_lane = lane
	if target_y >= 0.0:
		ground_y = target_y  ## 红色框内随机位置
	else:
		ground_y = Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
	global_position = Vector2(x, -55.0)
	velocity = Vector2(randf_range(-20, 20), 0.0)
	z_index = lane * 50 + 45
	scale = Vector2(size_multiplier, size_multiplier)  ## 应用大小倍率

## 初始化为小冰雹（分裂出来的）
func init_as_child(lane: int, pos: Vector2, vel: Vector2, size_type: String, size_mult: float = 1.0) -> void:
	is_child = true
	child_size_type = size_type
	size_multiplier = size_mult  ## 继承父冰雹的大小倍率
	target_lane = lane
	ground_y = Global.main_game.zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
	global_position = pos
	velocity = vel
	z_index = lane * 50 + 45
	scale = Vector2(size_mult, size_mult)  ## 应用大小倍率
	## 小冰雹不分裂
	has_split = true

## 应用小冰雹的尺寸属性（在_ready里调用，确保body节点已初始化）
func apply_child_size() -> void:
	if child_size_type == "3_4":
		body.texture = TEXTURE_3_4
		damage = 15.0
		stay_time = 1.75
	elif child_size_type == "2_4":
		body.texture = TEXTURE_2_4
		damage = 10.0
		stay_time = 1.4
	elif child_size_type == "1_4":
		body.texture = TEXTURE_1_4
		damage = 5.0
		stay_time = 1.05

## 首弹目标高度：按当前风级在 1 级和 12 级之间线性插值
## 普通冰雹与 1.5 倍大冰雹各有一套端点，互不影响
## 风级越界（0 级或 13 级以上）按端点值处理
func get_bounce_apex_target() -> float:
	var lv: int = clampi(wind_level, BOUNCE_APEX_LEVEL_MIN, BOUNCE_APEX_LEVEL_MAX)
	var span: int = BOUNCE_APEX_LEVEL_MAX - BOUNCE_APEX_LEVEL_MIN
	var t: float = 0.0
	if span > 0:
		t = float(lv - BOUNCE_APEX_LEVEL_MIN) / float(span)
	if size_multiplier > 1.0:
		return lerpf(BOUNCE_APEX_HEAVY_LEVEL1, BOUNCE_APEX_HEAVY_LEVEL12, t)
	return lerpf(BOUNCE_APEX_LEVEL1, BOUNCE_APEX_LEVEL12, t)

## 获取当前位置的地面y（屋顶用视觉化斜面，草坪/泳池用固定值）
const ROOF_GROUND_OFFSET: float = 10.0  ## 屋顶碰撞面统一下移10像素
## 右下坡参数（有名无实：参与碰撞和地面移动，但不参与发射面板投影）
const RIGHT_DOWNSLOPE_START_X: float = 775.0  ## 下坡起点x（红色框右边缘）
const RIGHT_DOWNSLOPE_LENGTH: float = 141.0    ## 下坡水平延伸长度（终点x=916，与紫色框右边界对齐）

## 检测某点是否在荷叶的Area2D碰撞体内（用于水花层级判断）
func _is_point_on_lily_pad(pos: Vector2) -> bool:
	var space_state = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collide_with_areas = true
	query.collide_with_bodies = false
	if area != null:
		query.exclude = [area.get_rid()]  ## 排除冰雹自己的Area2D
	var results = space_state.intersect_point(query)
	for result in results:
		var collider = result.collider
		if collider and is_instance_valid(collider):
			var parent = collider.get_parent()
			if parent and parent is Plant017LilyPad:
				return true
	return false
## 右下坡斜率与左斜面完全一致：122 / (x_range.y - x_range.x)，运行时动态计算
func get_current_ground_y() -> float:
	## 泳池/迷雾关卡水行（第3、4行，索引2、3）碰撞面往下移5像素
	var bg_type = Global.main_game.game_para.game_BG
	var is_pool: bool = (bg_type == ResourceLevelData.GameBg.Pool) or (bg_type == ResourceLevelData.GameBg.Fog)
	if is_pool and (target_lane == 2 or target_lane == 3):
		return ground_y + 5.0

	var mgs = Global.main_game.main_game_slope
	if mgs == null or mgs.all_slopes.size() == 0:
		return ground_y

	var slope = mgs.all_slopes[0]
	var x_range = slope.slope_global_pos_x_range
	var slope_height: float = 122.0
	var slope_factor: float = slope_height / (x_range.y - x_range.x)  ## 每向右1像素，y减少多少
	## 右下坡斜率：比左斜面小3度（速度不变，仅坡度变缓）
	var right_slope_factor: float = tan(atan(slope_factor) - deg_to_rad(3.0))
	var base_y: float = Global.main_game.zombie_manager.all_zombie_rows[target_lane].zombie_create_position.global_position.y
	var y_right: float = base_y  ## 右边（高端）

	if global_position.x >= x_range.y:
		if global_position.x >= RIGHT_DOWNSLOPE_START_X:
			## 右下坡区（有名无实：左高右低，沿坡向下=向右），坡度比左斜面小1度
			var dx: float = global_position.x - RIGHT_DOWNSLOPE_START_X
			return y_right + ROOF_GROUND_OFFSET + dx * right_slope_factor
		else:
			return y_right + ROOF_GROUND_OFFSET  ## 右边平面区
	else:
		## 斜面延伸区（从最左边自然延伸到x_range.y，左低右高）
		return y_right + (x_range.y - global_position.x) * slope_factor + ROOF_GROUND_OFFSET

func _physics_process(delta: float) -> void:
	if landed:
		stay_timer += delta
		if stay_timer >= stay_time and not fading:
			fading = true
			fade_and_delete()
		## 落地后移动：斜面重力（向左下滑）+ 右下坡重力（向右下滑）+ 风力，三者叠加
		## 淡出期间也继续移动和旋转，边滚边消失
		var mgs = Global.main_game.main_game_slope
		var on_slope: bool = false
		var on_right_downslope: bool = false
		if mgs != null and mgs.all_slopes.size() > 0:
			var x_range = mgs.all_slopes[0].slope_global_pos_x_range
			## 左斜面：从最左边(-9)到x_range.y，左低右高
			if global_position.x >= -9.0 and global_position.x <= x_range.y:
				on_slope = true
			## 右下坡（有名无实）：从RIGHT_DOWNSLOPE_START_X开始，左高右低
			if global_position.x >= RIGHT_DOWNSLOPE_START_X:
				on_right_downslope = true

		## 净水平速度（右为正，左为负）
		var net_speed: float = 0.0

		## 风力贡献（斜面和平面一样，不再减半；斜面重力单独模拟）
		if wind_level > 0 and wind_direction != 0:
			var wind_speed: float = 2.5 * float(wind_level * wind_level)
			net_speed += float(wind_direction) * wind_speed

		## 左斜面重力贡献：左低右高，沿斜面向下=向左，恒定62.5
		if on_slope:
			net_speed -= 62.5

		## 右下坡重力贡献：左高右低，沿斜面向下=向右，大小与左斜面完全一致
		if on_right_downslope:
			net_speed += 62.5

		## 滚动速度1秒渐变：从当前值平滑过渡到目标值net_speed
		## 有风时变化速率=|net_speed|，从0到目标正好1秒；无风时用360速率减速，1秒内停住
		var accel_rate: float = abs(net_speed) if abs(net_speed) > 0.01 else 360.0
		current_roll_speed = move_toward(current_roll_speed, net_speed, accel_rate * delta)

		## 移动（只要当前速度不为0就动，无风在斜面上也会滑）
		if abs(current_roll_speed) > 0.01:
			global_position.x += current_roll_speed * delta
			## 碰到地面线左边界直接删除
			if global_position.x < -9.0:
				queue_free()
				return
			## 碰到地面线右边界直接删除（泳池/迷雾虚线缩短一倍到845.5，其他关卡到916）
			var bg_type = Global.main_game.game_para.game_BG
			var is_pool: bool = (bg_type == ResourceLevelData.GameBg.Pool) or (bg_type == ResourceLevelData.GameBg.Fog)
			var ground_x_max: float = 815.0 if is_pool else 916.0
			if global_position.x > ground_x_max:
				queue_free()
				return
			## 泳池/迷雾水行滚动时的分区效果（与落地一致）
			if is_pool and (target_lane == 2 or target_lane == 3):
				var hx: float = global_position.x
				if (hx >= 31.0 and hx < 55.0) or (hx > 755.0 and hx < 780.0):
					queue_free()
					return
				elif hx >= 55.0 and hx <= 755.0:
					var splash = SceneRegistry.SPLASH.instantiate()
					get_parent().add_child(splash)
					splash.global_position = global_position
					splash.scale = Vector2(0.5 * size_multiplier, 0.5 * size_multiplier)  ## 冰雹水花缩小为1/2，大冰雹继承倍率
					## 碰到荷叶则水花在荷叶下方(z=0)，否则在植物上方(z=500)
					if _is_point_on_lily_pad(global_position):
						splash.set_deferred("z_index", 0)
					queue_free()
					return
			## 始终贴着地面（斜面自动平行，平面自动水平，右下坡自动沿坡）
			global_position.y = get_current_ground_y()
			## 滚动效果：旋转方向和移动方向一致
			var rot_dir: float = 1.0 if current_roll_speed > 0 else -1.0
			body.rotation += rot_dir * abs(current_roll_speed) * delta * 0.05
		return

	## 应用重力（方向可设置，默认竖直向下；风力系统会设置为垂直于发射面板）
	velocity += gravity_dir * gravity * delta
	global_position += velocity * delta
	body.rotation += velocity.length() * 0.001 * delta

	## 检查是否到达地面（屋顶视觉化斜面）
	var current_ground = get_current_ground_y()
	if global_position.y >= current_ground:
		global_position.y = current_ground
		## 落地时如果在地面碰撞线范围外（左右两边），直接删除，不淤积不反弹
		const GROUND_X_MIN: float = -9.0
		var bg_type = Global.main_game.game_para.game_BG
		var is_pool: bool = (bg_type == ResourceLevelData.GameBg.Pool) or (bg_type == ResourceLevelData.GameBg.Fog)
		var ground_x_max: float = 845.5 if is_pool else 916.0
		if global_position.x < GROUND_X_MIN or global_position.x > ground_x_max:
			queue_free()
			return
		## 泳池/迷雾关卡水行（第3、4行，索引2、3）五段分区：
		## [-9,31]地面反弹 / [31,50]直接消失 / [50,755]水花消失 / [755,780]直接消失 / [780,815]地面反弹
		var bg = Global.main_game.game_para.game_BG
		var is_pool_level: bool = (bg == ResourceLevelData.GameBg.Pool) or (bg == ResourceLevelData.GameBg.Fog)
		if is_pool_level and (target_lane == 2 or target_lane == 3):
			var hx: float = global_position.x
			if (hx >= 31.0 and hx < 55.0) or (hx > 755.0 and hx < 780.0):
				## 岸边过渡带：直接消失
				queue_free()
				return
			elif hx >= 55.0 and hx <= 755.0:
				## 水面：播放水花后消失
				var splash = SceneRegistry.SPLASH.instantiate()
				get_parent().add_child(splash)
				splash.global_position = global_position
				splash.scale = Vector2(0.5 * size_multiplier, 0.5 * size_multiplier)  ## 冰雹水花缩小为1/2，大冰雹继承倍率
				## 碰到荷叶则水花在荷叶下方(z=0)，否则在植物上方(z=500)
				if _is_point_on_lily_pad(global_position):
					splash.set_deferred("z_index", 0)
				queue_free()
				return
			## 其余区间（[-9,31]和[780,815]）当作地面，正常反弹
		bounce_count += 1  ## 记录落地次数
		if abs(velocity.y) > min_bounce_speed:
			## 第一次落地时尝试分裂（只有大冰雹才分裂）
			if not has_split and not is_child:
				has_split = true
				try_split()
				## 如果分裂了，原冰雹消失
				if has_split and get_parent() != null:
					queue_free()
					return
			## 首跳（整颗冰雹，普通与大冰雹各有一套线性端点）：直接按目标高度给弹起速度
			## 分裂碎片不参与，仍按系数算，保持贴地乱滚
			if bounce_count == 1 and not is_child:
				var apex: float = get_bounce_apex_target()
				var bounce_speed: float = sqrt(2.0 * gravity * apex)
				## 物理约束：弹起速度不能超过落地速度
				bounce_speed = minf(bounce_speed, absf(velocity.y))
				velocity.y = -signf(velocity.y) * bounce_speed
			else:
				## 后续弹跳 / 分裂碎片：仍按系数逐级衰减
				var heavy_factor: float = 1.0
				if size_multiplier > 1.0:
					## 大冰雹第二跳起不再额外打折；碎片保持 0.75 折的笨重手感
					heavy_factor = HEAVY_FACTOR_FIRST if is_child else HEAVY_FACTOR_LATER
				velocity.y = -velocity.y * bounce_damping * heavy_factor
			velocity.x *= 0.6
		else:
			velocity = Vector2.ZERO
			landed = true
			stay_timer = 0.0
			current_roll_speed = 0.0  ## 从0开始，1秒内渐变到目标滚动速度
			## 落地后禁用Area2D碰撞检测，避免大量冰雹堆叠时O(n²)碰撞检测导致掉帧
			if area != null:
				area.monitoring = false
				area.monitorable = false

## 尝试分裂（根据落地次数递减分裂概率）
func try_split() -> void:
	var roll: float = randf()
	var bounce_vel_y: float = -abs(velocity.y) * bounce_damping

	## 不分裂概率表：[落地次数-1][风力档位]
	## 落地次数：0=第1次, 1=第2次, 2=第3次
	## 风力档位：0=1~5级, 1=6~8级, 2=9~12级
	const NO_SPLIT_TABLE = [
		[0.40, 0.30, 0.15],  # 第1次落地
		[0.60, 0.50, 0.35],  # 第2次落地
		[0.80, 0.70, 0.55],  # 第3次落地
	]
	var no_split_chance: float
	if bounce_count >= 4:
		no_split_chance = 1.0  ## 第4次及以上强制不分裂
	else:
		var tier: int = 0
		if wind_level >= 9:
			tier = 2
		elif wind_level >= 6:
			tier = 1
		no_split_chance = NO_SPLIT_TABLE[bounce_count - 1][tier]

	## 分裂成2/3/4个的概率相等（各占1/3）
	var split_chance: float = 1.0 - no_split_chance
	var chance_2: float = split_chance / 3.0
	var chance_3: float = split_chance / 3.0
	var chance_4: float = split_chance / 3.0

	if roll < no_split_chance:
		## 不分裂
		has_split = false
		return
	elif roll < no_split_chance + chance_2:
		## 分裂成2个3/4
		spawn_children(2, "3_4", bounce_vel_y)
	elif roll < no_split_chance + chance_2 + chance_3:
		## 分裂成3个2/4
		spawn_children(3, "2_4", bounce_vel_y)
	else:
		## 分裂成4个1/4
		spawn_children(4, "1_4", bounce_vel_y)

## 生成小冰雹（预设角度和初速度）
func spawn_children(count: int, size_type: String, bounce_vel_y: float) -> void:
	var hail_scene = preload("res://scenes/bullet/hail_stone.tscn")
	var speed: float = 255.0  ## 统一初速度，不会飞得太远
	var angles: Array = []

	## 6级风以上：分裂方向统一朝风向（右风朝右，左风朝左），不再随机左右
	var use_wind_angles: bool = wind_level >= 6 and wind_direction != 0
	var forced_side: int = wind_direction

	if count == 2:
		if use_wind_angles:
			## 6级风以上：45°和30°，都朝风向一侧（避免重叠）
			angles = [
				{"deg": 45.0, "side": forced_side},
				{"deg": 30.0, "side": forced_side},
			]
		else:
			## 5级风以内：左60度，右60度
			angles = [
				{"deg": 60.0, "side": -1},  ## 左上方60度
				{"deg": 60.0, "side": 1},   ## 右上方60度
			]
	elif count == 3:
		if use_wind_angles:
			## 6级风以上：45/60/30°，都朝风向一侧
			angles = [
				{"deg": 45.0, "side": forced_side},
				{"deg": 60.0, "side": forced_side},
				{"deg": 30.0, "side": forced_side},
			]
		else:
			## 一分为三：左/右45度随机，左/右60度随机，左/右30度随机
			angles = [
				{"deg": 45.0, "side": 1 if randf() > 0.5 else -1},
				{"deg": 60.0, "side": 1 if randf() > 0.5 else -1},
				{"deg": 30.0, "side": 1 if randf() > 0.5 else -1},
			]
	elif count == 4:
		if use_wind_angles:
			## 6级风以上：75/45/30/15°，都朝风向一侧
			angles = [
				{"deg": 75.0, "side": forced_side},
				{"deg": 45.0, "side": forced_side},
				{"deg": 30.0, "side": forced_side},
				{"deg": 15.0, "side": forced_side},
			]
		else:
			## 一分为四：75/45/30/15度，每个左右随机
			angles = [
				{"deg": 75.0, "side": 1 if randf() > 0.5 else -1},
				{"deg": 45.0, "side": 1 if randf() > 0.5 else -1},
				{"deg": 30.0, "side": 1 if randf() > 0.5 else -1},
				{"deg": 15.0, "side": 1 if randf() > 0.5 else -1},
			]

	for i in range(count):
		var child: HailStone = hail_scene.instantiate()
		var angle_info = angles[i]
		var deg: float = angle_info["deg"]
		var side: int = angle_info["side"]
		## 角度转弧度，计算速度分量（与水平方向夹角，向上为正）
		var rad: float = deg * PI / 180.0
		var vx: float = side * speed * cos(rad)
		var vy: float = -speed * sin(rad)
		## 位置稍微错开
		var offset_x: float = randf_range(-8, 8)
		var child_vel: Vector2 = Vector2(vx, vy)
		child.init_as_child(target_lane, global_position + Vector2(offset_x, 0), child_vel, size_type, size_multiplier)
		## 继承父冰雹的风力信息（落地后也能被风吹动）
		child.wind_level = wind_level
		child.wind_direction = wind_direction
		get_parent().add_child(child)

## 碰到僵尸时造成伤害
func _on_area_entered(area: Area2D) -> void:
	if has_dealt_damage:
		return
	var enemy = area.owner
	if enemy is Zombie000Base:
		if enemy.lane == target_lane:
			has_dealt_damage = true
			enemy.hp_component.be_hurt(damage)
			if enemy.hp_component.curr_hp_armor2 <= 0:
				enemy.be_ice_decelerate(time_be_decelerated, true)

## 淡出并删除
func fade_and_delete() -> void:
	var tween = create_tween()
	tween.tween_property(body, "modulate:a", 0.0, fade_time)
	tween.tween_callback(Callable(self, "queue_free"))
