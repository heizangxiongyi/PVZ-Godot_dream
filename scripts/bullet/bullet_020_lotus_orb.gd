extends Bullet000ParabolaBase
class_name Bullet020LotusOrb

## 藕花仙子抛出的水球
##
## 轨迹完全沿用西瓜投手那一套（贝塞尔抛物线 + 逐帧追踪目标修正 + 落地攻击空气），
## 外观借琼浆玉露的水球贴图（55×55），飞行时自转。
## 与西瓜的区别：不溅射、不穿透防具（Norm）、命中后额外挂湿身，
## 以及**命中后会在附近的僵尸头上继续弹射**（王者荣耀甄姬二技能那种）。

## 命中后僵尸湿身持续时间（与琼浆玉露的水球一致）
@export var wet_time: float = 8.0

## 出手停顿：子弹生成后先在出生点停这么久，再开始沿抛物线飞。
## 默认 0 = 生成即起飞。早期为了把「真弹出生点」和「假球最后一帧」对齐，
## 曾设成 1/12（攻击动画一帧），代价是球在嘴边定住 83ms 才窜出去，
## 明显发顿。现在假球帧位已经贴住出生点，不再需要这个停顿。
## 若将来抛物线起点改回头顶、又需要让球在嘴边多留一帧，可以设回 1.0 / 12.0。
@export var launch_delay: float = 0.0

@export_group("弹射")
## 首发命中之后还能再跳几次（0 = 老行为，砸一次就消失）；总命中次数 = 1 + 这个值
@export var max_bounce_times: int = 5
## 找下一只僵尸的搜索半径（px）：以圆心画圆，**圆内随机挑一只**，跟远近无关
## 140 与水电反应 `conduct_electric_chain()` 的 CHAIN_RADIUS 完全一致。
## ⚠️ 行距约 96，所以跨行时横向只剩 ±102（sqrt(140²-96²)），本行是 ±140。
@export var bounce_radius: float = 140.0
## 每一跳最多跨几行（1 = 以球**当前所在行**为基准的上下相邻两行；0 = 只在本行弹）
## 注意：球每跳都会搬到自己命中的那一行，所以这个范围是「相对当前行」的，
## 连跳几次可以一路挪到很远的行去。
@export_range(0, 3, 1) var bounce_lane_range: int = 1
## 每一跳的抛物弧高（px，负值向上，跟 parabola_height 同一个口径）
@export var bounce_arc_height: float = -110.0
## 每一跳的飞行速度（px/s，跟首发 600 一致）
@export var bounce_speed: float = 600.0
## 伤害衰减：第 n 次命中伤害 = 首发伤害 × factor^n（1.0 = 每次都是满伤害）
@export var bounce_damage_decay: float = 1.0

@export_group("溅射")
## 溅射总伤害：与西瓜 `SpatterComponent.sum_attack_value` 完全一致（574）。
## 每次命中按「范围内僵尸数量」均分，结果再被下面两个值钳制。
## ⚠️ 因为上限只有 26，而 574/1 一直到 574/22 都 ≥ 26，
##    所以实战里每只额外僵尸基本恒等于 26 点（西瓜本体也是这个结果）。
@export var spatter_sum_attack_value: int = 574
## 单只僵尸能拿到的溅射伤害上下限：与西瓜 `range_attack_value = (1, 26)` 一致
@export var spatter_damage_min: int = 1
@export var spatter_damage_max: int = 26
## 溅射半径：以**落点僵尸那个节点**的 x 为圆心，前后各这么多像素。
## 西瓜是胶囊 60×300、覆盖本行 ±1 行；水球只取落点那一行的 ±35
## （一格宽约 76~80，所以打进僵尸堆才会扫到第二只）。
@export_range(0.0, 200.0, 5.0) var spatter_range_x: float = 35.0

@export_group("大招挂水")
## 大招（佛光水球）命中后，以**落点 + wet_area_offset** 为中心的一个矩形，
## 框内的僵尸全部挂水。这一套数据同时决定：落地挂水、漩涡跳伤、减速、牵引。
##
## 294 × 287 = 早期「3 格 × 3 行」228×285，再按手感左右各放宽 33。
## 故意不按格子对齐：水球砸在僵尸身上，落点可能贴着格边，
## 用它自己的位置当中心，框住谁就是谁，观感和脚下那圈漩涡一致。
@export var wet_area_size: Vector2 = Vector2(294.0, 287.0)
## 矩形中心相对落点（僵尸脚底）的偏移，屏幕 y 向下。默认 -38 = 整体上移 38px：
## 脚下那圈漩涡贴图自己比脚底高 35px，判定中心跟着它走，
## 否则「框的上半截」看起来盖住了僵尸，实际还没进判定。
@export var wet_area_offset: Vector2 = Vector2(0.0, -38.0)
## 调试用：把上面那个矩形用蓝色线框画出来。定稿后关掉即可，判定逻辑不受影响。
@export var show_wet_area_debug: bool = true

@export_group("命中间隔")
## 每次命中结算后，这么多秒之内忽略碰撞框的上报。
##
## 🔴 为什么需要：两只僵尸受击框重叠时，球在**飞向 A 的路上**就已经在 B 的框里了，
## 于是 A、B 两根 area_entered 会在同一个物理帧里连着触发 —— 零时间差打两只，
## 肉眼就是「一个球同时砸中两个、中间没有弹射」（用户报的老问题）。
## 开一个短窗，逼球先飞出去，第二只靠「落下时重新进入」或「落地脚下补判」结算。
##
## ⚠️ 窗口只拦 `_on_area_2d_attack_area_entered`，**不能拦** `_physics_process` 里
##    `eased_t >= 1 → attack_once(null)` 那条到期兜底，否则球飞到头上会被判成砸空、
##    直接 _finish()，第二只永远打不到。
@export var hit_grace_time: float = 0.2
## 窗口期内球还必须**飞离起跳点**这么远，窗口才真正解除（px）。
## 安全阀：万一时间先到、球还压在原地（重叠时的竖直小跳），不至于被立刻重复命中。
@export var hit_grace_min_dist: float = 24.0

## 落地时「脚下这只」也算命中——球贴着僵尸时 area_entered 不会再触发，
## 靠这个半径兜住
const LAND_HIT_RADIUS: float = 90.0

## 停顿剩余时间
var _launch_delay_left := 0.0

## ── 命中音效 ──
## 借琼浆玉露水爆那一发（component_bomb_water 里的 bomb_sfx = &"water_bomb"，
## 资源实际是 zombiesplash.ogg）。音量跟玉露本体保持一致 = +6 dB，不做衰减。
## 西瓜的 melonimpact 已经在场景里关掉（type_bullet_SFX = 0 = Null，不会两声叠着响）。
## 每一跳都会响一次，不做去重。
const SFX_ON_HIT: StringName = &"water_bomb"
const SFX_ON_HIT_VOLUME_DB: float = 6.0

## 命中水花的横向偏移（px，负 = 左）。
## 基类把特效原点对齐受击点，看着偏右，所以整体往左推。
## 纵向不再需要偏移：水花的 y 直接取 `_enemy_head_pos()` 算出的头部高度
## （见该函数的注释 —— 受击框组件的原点在脚底，不能直接拿来当锚）。
const FX_OFFSET_X: float = -20.0

## 弹射落点的横向修正（px，负 = 左），**只作用于弹射的瞄准点**。
##
## 受击框是居中 40 宽的胶囊（`x = 0` ± 20），但僵尸身体是前倾的，
## 视觉上的「头中心」在受击框 x 左边约 20px。所以瞄 `hurt_box_component.x` 的球，
## 从上方垂下来时正好砸在**后脑勺**（11-04 用户报的「弹射落点偏后脑勺」）。
## 证据不是猜的：水花贴图（splash1/2/3）alpha 包围盒水平**居中**（dx≈0），
## 所以 `FX_OFFSET_X = -20` 纯属锚点修正 —— 同一个锚点，球当然也要 -20，
## 这样球停的位置和水花炸的位置完全重合。
## ⚠️ 改这个值必须同时保证基类的追踪口径没被带偏：基类现在拿「敌人受击框 x
## 和上一帧的自己」比来累计位移（见 bullet_000_parabola_base._physics_process），
## 瞄准点偏离受击框不会再凭空吃 `max_diff_x` 预算。
const AIM_OFFSET_X: float = -20.0

## 头部相对「受击框顶边」往下多少（px）。0 = 正好压在框顶，
## 往下一小截看着才是「砸在头顶上」而不是浮在上面。
const HEAD_INSET: float = 12.0

## 受击框信息取不到时的兜底高度（相对僵尸原点，负 = 上）
const HEAD_FALLBACK_Y: float = -90.0

## 球要低到这个高度以内才算「够得着头」（px）。
## 球比头顶还低这么多时，说明正在从下方升上来，先不结算。
const HEAD_REACH_TOLERANCE: float = 6.0

## 剩余可弹射次数
var _bounce_left := 0
## 本次攻击已经挨过伤害的僵尸 → 挨打时的「弹射轮次」。
##
## ⚠️ 它**不是禁打名单**，只是弹射选目标时的**降权标记**（见 _find_target）：
##    圈里还有没挨过的就跳它们，实在没得选了才回来跳这些。
##
## 🔴 挨过伤害的僵尸自己也分两档，不能一视同仁：
##    · 在**更早的弹射**里挨过的 —— 优先级中等；
##    · 在**刚刚这一下**（最近一轮）里挨过的 —— 优先级最低。
##    这样球才会在两小撮僵尸之间来回跑，而不是赖在刚打完的那一堆里内部消化：
##    打完左边 →（右边没挨过，最高）弹右边 →（左边是早前挨的、右边是刚挨的）
##    → 优先回左边，而不是在右边那一小撮里再挑一只。
##    ⚠️ 直击 80 和被溅射挂到的，都算「挨过」，两者平级 —— 分档只看**时间**，不看伤害来源。
var _hit_round: Dictionary = {}
## 当前是第几轮结算。一次 `attack_once()` = 一轮：它打出的直击 + 由它带出的溅射
## 全部记成同一轮（同一"下"），下一跳的命中才 `_round += 1`。
var _round := 0
## 场景里配的原始伤害（弹射衰减按它算，不按被改过的 attack_value 算）
var _base_attack_value := 0
## 正在消散，防止落地那一帧被 _physics_process 反复调 attack_once(null)
var _is_finishing := false
## 同一物理帧内挡 area_entered 的重复上报：同一只僵尸在一帧里只结算一次。
## 跨帧再报同一只就是球真的又飞回它身上了，那是正常命中，不拦。
var _last_hit_enemy: Character000Base = null
var _last_hit_frame: int = -1

## 命中后免重入窗口：剩余时间、起算点、是否已经开过窗
var _grace_left := 0.0
var _grace_origin := Vector2.ZERO
var _grace_started := false


func _ready() -> void:
	super()
	## 伤害飘字走水色（#1fd3bf）
	damage_element = Global.E_DamageElement.Water
	_launch_delay_left = launch_delay
	_base_attack_value = attack_value
	_bounce_left = max_bounce_times
	## 基类在 curr_attack_num >= max_attack_num 时会自毁，弹射要多次命中，
	## 这里强制改成「无限次数」，由本脚本自己数弹射次数
	max_attack_num = -1


## 首发阶段是否已经切到「瞄头」模式
##
## false（首发）：完全走基类默认瞄准点 —— 第一发的轨迹就是西瓜那一套，
##                只是把西瓜换成水球，一个多余参数都不加。
## true（弹射）：改成真瞄头顶。因为基类默认瞄的是 `hurt_box + (0,-20)`，
##                而受击框组件的原点在僵尸**脚底**，那一发实际指向小腿；
##                普通子弹从高处落下来、在受击框顶边就被 area_entered 截停，
##                所以看不出来，但弹射是「从头顶跳到头顶」，起点就在上半身，
##                再往小腿瞄就会一路往下砸、水花开在腰上甚至脚上（已踩过）。
var _aim_at_head := false


## 覆写基类瞄准点：首发原样交给基类，弹射起才换成真正的头顶
func get_aim_global_pos(enemy: Character000Base) -> Vector2:
	if _aim_at_head:
		## 横向再补 AIM_OFFSET_X：`_enemy_head_pos` 的 x 取的是受击框 x（居中 40 宽），
		## 而视觉头中心在它左边约 20px，不补就会砸在后脑勺（见 AIM_OFFSET_X 注释）。
		## 水花仍然只用 `_enemy_head_pos + FX_OFFSET_X`，两个值相等 → 球与水花重合。
		return _enemy_head_pos(enemy) + Vector2(AIM_OFFSET_X, 0.0)
	return super(enemy)


## 僵尸头顶的世界坐标 = 受击框形状包围盒的顶边 + HEAD_INSET
##
## 取形状包围盒而不是写死数值，是为了自动适配不同身高（普通/巨人/小鬼/骑乘）
## 和不同防具（铁桶、报纸框的受击框更高，水花就会落在桶顶，也合理）。
## 受击框结构：Character → HurtBoxComponent（原点 = 脚底）→ %HurtBoxReal（Area2D）
##            → CollisionShape2D（典型 offset (0,-50)，胶囊高 100，正好盖住脚到头）
##
## 🔴 **横向一律取 `hurt_box_component.global_position.x`，跟基类完全同口径**：
##    1. 受击框组件本身带横向偏移（普通僵尸 `HurtBoxComponent.position = (-7, 0)`），
##       用 `enemy.global_position.x` 会让落点整体右移那几个像素 → 砸到「后脑勺后方」（05:47 踩过）。
##    2. 也不能用形状自己的 x：冰车（+20）、雪橇（+40）的形状是偏的。
##       基类的追踪预算算的是 `abs(受击框x - 瞄准点x)`，瞄准点一旦和受击框差 20，
##       每帧都凭空累加 20，十几帧就撑爆 `max_diff_x` 把瞄准点冻住。
##    只把**纵向**换成头顶，横向一个像素都不动。
func _enemy_head_pos(enemy: Character000Base) -> Vector2:
	if not is_instance_valid(enemy):
		return Vector2.ZERO
	var origin: Vector2 = enemy.global_position
	var hb := enemy.hurt_box_component as HurtBoxComponent
	if not is_instance_valid(hb):
		return origin + Vector2(0.0, HEAD_FALLBACK_Y)
	var real_box := hb.hurt_box_real
	if not is_instance_valid(real_box):
		return hb.global_position + Vector2(0.0, HEAD_FALLBACK_Y)
	var top := INF
	for child in real_box.get_children():
		if child is CollisionShape2D:
			var cs: CollisionShape2D = child
			var h := _hurt_shape_height(cs.shape)
			if h <= 0.0:
				continue
			top = minf(top, cs.global_position.y - h * 0.5)
		elif child is CollisionPolygon2D:
			var cp: CollisionPolygon2D = child
			if cp.disabled or cp.polygon.is_empty():
				continue
			var poly_top := INF
			for p: Vector2 in cp.polygon:
				poly_top = minf(poly_top, cp.to_global(p).y)
			top = minf(top, poly_top)
	if top == INF:
		return hb.global_position + Vector2(0.0, HEAD_FALLBACK_Y)
	return Vector2(hb.global_position.x, top + HEAD_INSET)


## 各类碰撞形状的高度（算不出就返回 0，调用方跳过）
func _hurt_shape_height(shape: Shape2D) -> float:
	if shape == null:
		return 0.0
	if shape is CapsuleShape2D:
		return (shape as CapsuleShape2D).height
	if shape is RectangleShape2D:
		return (shape as RectangleShape2D).size.y
	if shape is CircleShape2D:
		return (shape as CircleShape2D).radius * 2.0
	return 0.0


func _can_hit_before_umbrella() -> bool:
	return true


func _physics_process(delta: float) -> void:
	## 停顿期间不推进贝塞尔时间，位置就钉在出生点
	if _launch_delay_left > 0.0:
		_launch_delay_left -= delta
		return
	if _grace_left > 0.0:
		_grace_left -= delta
	super(delta)


## 命中后免重入：窗口期内的碰撞上报一律无视
##
## 只需要拦这一层。`attack_once()` 本身不能改，因为到期兜底（砸空 → 找脚下僵尸）
## 也得从 `attack_once()` 走，拦在那里会让球飞到头上反而打不到人。
func _on_area_2d_attack_area_entered(area: Area2D) -> void:
	if _is_in_hit_grace():
		return
	## 只认「从上方落到头顶」的命中。
	## 球还在瞄准点下方（y 更大）说明它正从**下方升上来**——受击框是从脚到头一整条，
	## 跨行弹射的上升段会先撞到框底，那一帧结算就是「球在脚底炸、水花在头顶」。
	## 这里放它继续飞，到头顶后自然由 `eased_t >= 1` 的到期兜底结算，位置就统一了。
	var hit_target := target_enemy
	if _flying_to_umbrella and area.owner is Zombie000Base:
		hit_target = area.owner
	if is_instance_valid(hit_target):
		if global_position.y > _enemy_head_pos(hit_target).y + HEAD_REACH_TOLERANCE:
			return
	super(area)


## 现在是否还处在「刚结算完、先别急着再结算」的封锁期
func _is_in_hit_grace() -> bool:
	if not _grace_started:
		return false
	if _grace_left > 0.0:
		return true
	## 时间到了但球还压在起跳点附近（重叠僵尸时那一跳几乎是原地竖直上下），
	## 继续封锁，等它真的飞走
	return global_position.distance_squared_to(_grace_origin) < hit_grace_min_dist * hit_grace_min_dist


## 开一个免重入窗口。每次结算伤害之后调用（首发和每一次弹射都要）
func _open_hit_grace() -> void:
	_grace_started = true
	_grace_left = hit_grace_time
	_grace_origin = global_position


## 攻击一次（重写基类：基类只会结算一次并把特效节点消耗掉，弹射要打好几次）
##
## [param enemy]: 命中的敌人；落地砸空时是 null
func attack_once(enemy: Character000Base) -> void:
	if _is_finishing:
		return
	_release_umbrella_damage()
	_restore_umbrella_body_layer()
	if targets_ground:
		if enemy == null:
			enemy = _first_contact()
		# 首投和接力使用扫掠碰撞，命中后的连跳恢复水球自己的判定。
		targets_ground = false
		_umbrella_arc_active = false
		if enemy == null:
			_finish_hit(global_position)
			return
	# 首次命中或落地后，由水球自己的弹射逻辑接管，不能再飞回原来的伞。
	if _flying_to_umbrella:
		_flying_to_umbrella = false
		_relay_umbrella = null
		_falling_without_umbrella = false

	# 探路连跳有时在保护间隔内入框，落到头顶时不会再次触发 area_entered。
	# 用本跳的终点复核原目标，避免把头顶到脚底的垂直距离当成落点偏差。
	if enemy == null and _aim_at_head and _ground_relay_targets.is_valid():
		global_position = enemy_last_global_pos
		update_shadow_global_pos()
		var locked := target_enemy as Zombie000Base if is_instance_valid(target_enemy) else null
		if is_instance_valid(locked) and not locked.is_queued_for_deletion() and not locked.is_death \
				and not locked.is_hypno and locked.lane == lane and not locked.hp_component.is_death \
				and locked.hurt_box_component.is_enabling and (locked.curr_be_attack_status & can_attack_zombie_status) \
				and global_position.distance_to(get_aim_global_pos(locked)) <= LAND_HIT_RADIUS:
			enemy = locked

	## ① 砸空（落点没僵尸 / 目标半路被打死）：先看脚下，再试弹射，都不行才消散
	##    这种情况没有「被打中的僵尸」可当圆心，才退回老办法：把球投影到本行地面
	if not is_instance_valid(enemy):
		var ground_center := Vector2(global_position.x, _lane_ground_y(lane, global_position.y))
		var under := _find_target(ground_center, LAND_HIT_RADIUS)
		if is_instance_valid(under):
			attack_once(under)
			return
		## 🔴 首发的球一次都没命中过（`curr_attack_num == 0`，目标在落地前就被打死了）：
		##    **不弹射**，砸地出水花直接消散。
		##
		##    之前是走的「落地补弹一次」——以落点为圆心 140px 随机跳向相邻行。
		##    结果玩家看到的是「球明明砸在地上，隔壁行的僵尸却掉了 80 点」，
		##    尤其是相邻行时：受击框高 100、行距只有 101，路障的头顶几乎贴着上一行地面，
		##    弹过去的弧线又矮又短（约 0.4s），水花还炸在本行地面的高度上，
		##    完全看不出发生过弹跳。
		##
		##    ⚠️ 只拦「从没命中过」的球。已经打中过僵尸的（弹射链中途目标又死）
		##    落地照样按原规则继续弹 —— 那是弹射的正常延续，不是凭空跳。
		##    脚下补判（上面那一段）同样不受影响：落点正下方同行的僵尸该砸还是要砸。
		if curr_attack_num == 0:
			_finish_hit(global_position)
			return
		if _try_bounce(ground_center):
			return
		_finish_hit(global_position)
		return

	## ② 同一只僵尸在**同一物理帧**里只结算一次。
	##    只挡 area_entered 在一帧内对同一只的重复上报；球弹走之后跨帧再飞回它身上，
	##    那是真的又一次命中，正常结算（用户要的「没得选了就再打它」）。
	var hit_frame: int = Engine.get_physics_frames()
	if enemy == _last_hit_enemy and hit_frame == _last_hit_frame:
		return
	_last_hit_enemy = enemy
	_last_hit_frame = hit_frame
	## 新一轮结算：直击这只 + 下面 _spatter() 刮到的那些，全部记成同一个轮次号。
	## 「刚刚这一下」就是 _round 这个值，更早的弹射都是比它小的号（见 _find_target）。
	_round += 1
	_hit_round[enemy] = _round

	## ③ 结算伤害。attack_value 是成员变量，_attack_enemy 直接读它
	##    ⚠️ 衰减序号必须用 curr_attack_num（只数直击、只数这一发），
	##    不能用 _hit_round.size()：那张表里混着被溅射的僵尸，
	##    数量会跳着涨，衰减倍率会算错。
	curr_attack_num += 1
	attack_value = _damage_of_hit(curr_attack_num - 1) * umbrella_damage_multiplier
	var prev_source: StringName = Global.push_damage_source(damage_source, damage_boost)
	_attack_enemy(enemy)
	Global.pop_damage_source(prev_source)

	## ④ 水属性额外挂湿身。from_pea 传 false：这不是豌豆类的水
	enemy.be_wet(wet_time)

	## ④·5 范围伤害：落点那只前后 35px 内的同批一起挨打（公式照抄西瓜，见 _spatter）
	_spatter(enemy)

	## ⑤ 水花画在僵尸头顶：位置固定取 `_enemy_head_pos`，**不跟瞄准点走**。
	##    首发是普通投手弹道（瞄小腿、在受击框顶边被截停），弹射才瞄头；
	##    若这里跟着 get_aim_global_pos()，首发的水花就会掉到小腿上。
	##    也不要用 global_position.y（球位置，会随进入受击框的高度漂）。
	_spawn_splash(_enemy_head_pos(enemy) + Vector2(FX_OFFSET_X, 0.0))
	SoundManager.play_character_SFX(SFX_ON_HIT, SFX_ON_HIT_VOLUME_DB)

	## ⑤·2 大招专属：佛光水球命中 → 脚下涌出水漩涡 + 落点周围矩形内的僵尸全部挂水
	_spawn_ultimate_vortex(enemy)
	_wet_around(enemy)

	## ⑤·5 开免重入窗口：从这一刻起 hit_grace_time 秒内（且没飞离起跳点前）
	##      不再吃任何 area_entered。重叠僵尸的「同一帧连打两只」就断在这里。
	##      必须开在 _bounce_to() 之前/之后都无所谓（球的位置还没动），
	##      但要在 ⑥ 之前，否则 _try_bounce 内部已经起跳了。
	_open_hit_grace()

	## ⑥ 大招球**不弹射**：命中一次就消散，后续 5 次持续伤害全交给脚下的漩涡
	##    （佛光球是「一次性大招载体」，弹射次数对它是无意义的，
	##      而且弹射会让每只命中的僵尸各生成一个漩涡，伤害叠得离谱）
	if has_meta(&"ultimate_halo"):
		_finish()
		return
	## ⑥ 还有弹射次数就飞向下一只，没有就消散
	##    圆心就是**这只正在挨打的僵尸的位置**（不是球砸在头上的那个点）；
	##    exclude 传它自己，免得原地跳自己（距离 0 必然命中、原地空转）
	if _try_bounce(enemy.global_position, enemy):
		return
	_finish()


## 第 [param index] 次命中的伤害（index = 0 是首发）
func _damage_of_hit(index: int) -> int:
	if index <= 0 or is_equal_approx(bounce_damage_decay, 1.0):
		return _base_attack_value
	return maxi(1, roundi(_base_attack_value * pow(bounce_damage_decay, index)))


## 范围伤害：公式与西瓜 `SpatterComponent` 完全相同，只是范围缩小
##
## 西瓜的算法（`spatter_component.gd:47`）：
##     damage_per_enemy = clampi(sum_attack_value / 命中数量, 1, 26)
## 也就是「总量固定、按被打到的僵尸数量均分、单只钳在 1~26」。
## 直击的那只不算进溅射名单（西瓜里也是 `if direct_hit_enemy == enemy: continue`），
## 它自己吃 `attack_value`（80）。
##
## 唯一不同是选目标的方式：
## 西瓜靠 `Area2DSpatter`（胶囊 60×300）靠物理重叠，但水球每跳落点都是瞬移的，
## Area2D 的重叠列表要等下一个物理帧才刷新，落地那一帧会漏人，
## 所以这里直接遍历僵尸表按 |dx| 判定 —— 同一个公式、同一套钳制，只是换了个检索手段。
func _orb_targets() -> Array:
	if _ground_relay_targets.is_valid():
		return _ground_relay_targets.call()
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return []
	return game.zombie_manager.all_zombies_1d


func _can_finish_with_splash(contact: Vector2, front: Zombie000Base, rear: Zombie000Base) -> bool:
	if not targets_ground:
		return super(contact, front, rear)
	var hp := front.hp_component as HpComponentZombie
	if not hp or hp.remaining_pult_hp() > spatter_damage_max * UMBRELLA_DAMAGE_MULTIPLIER:
		return false
	var victims := _splash_victims(rear)
	if not victims.has(front) or _splash_damage(victims.size(), UMBRELLA_DAMAGE_MULTIPLIER) < hp.remaining_pult_hp():
		return false
	return _predict_umbrella_impact(front.get_world_2d().direct_space_state, contact, rear).is_finite()


func _splash_victims(direct_hit: Character000Base) -> Array[Character000Base]:
	## 圆心 = 落点僵尸那个节点（不是球砸在头顶的位置）
	var center_x: float = direct_hit.global_position.x
	var victims: Array[Character000Base] = []
	for z: Zombie000Base in _orb_targets():
		if not is_instance_valid(z):
			continue
		if z == direct_hit:
			continue
		if not is_instance_valid(z.hp_component) or z.hp_component.is_death:
			continue
		## ⚠️ 这里**不排除** _hit_round：名单只决定「球下一跳往谁头上飞」，
		##    不管范围伤害。已经挨过打的那只，只要站在落点 ±35 里，该吃的溅射照吃。
		## 只在自己这一行扩散（西瓜是 ±1 行；水球范围窄，不跨行）
		if z.lane != direct_hit.lane:
			continue
		if absf(z.global_position.x - center_x) > spatter_range_x:
			continue
		if (z.curr_be_attack_status & can_attack_zombie_status) == 0:
			continue
		victims.append(z)
	return victims


func _splash_damage(count: int, multiplier: int) -> int:
	return clampi(int(float(spatter_sum_attack_value) / count), spatter_damage_min, spatter_damage_max) * multiplier


func _spatter(direct_hit: Character000Base) -> void:
	if not is_instance_valid(direct_hit):
		return
	var victims := _splash_victims(direct_hit)
	if victims.is_empty():
		return
	var dmg := _splash_damage(victims.size(), umbrella_damage_multiplier)
	for z: Character000Base in victims:
		var prev_source: StringName = Global.push_damage_source(damage_source, damage_boost)
		## 攻击模式跟直击保持一致（= bullet_mode，西瓜同款 Penetration 穿门打本体）。
		## 🔴 不要写死 Norm：直击穿门、溅射却被铁门挡住的话，
		##    会出现「同一发打铁门僵尸，本体掉血但旁边那只隔着门没掉」的怪事。
		z.be_attacked_bullet(dmg, bullet_mode, true, false, Global.E_DamageElement.Water)
		Global.pop_damage_source(prev_source)
		## 水球的水本来就带湿身，被溅到的一起湿
		if z is Zombie000Base:
			(z as Zombie000Base).be_wet(wet_time)
		## 🔴 被这一轮的溅射挂到水 = 这一"下"已经挨过攻击：
		## 记成**同一个轮次号** `_round`，和上面的直击同档（直击 80 与溅射平级，
		## 分档只看时间先后，不看伤害来源）。这只影响「球往谁头上飞」的优先级，
		## 不影响范围伤害 —— 它照样会被后续的溅射刮到。
		_hit_round[z] = _round


## 尝试弹射到下一只僵尸
##
## [param center_pos]: 圆心 = 上一只被打中的僵尸的 global_position（跟电链同一个口径）
## [param exclude_enemy]: 刚打中的那一只，不让球原地跳自己
## [return]: true = 已经开始下一跳（子弹保留）；false = 附近没有可跳的目标
func _try_bounce(center_pos: Vector2, exclude_enemy: Character000Base = null) -> bool:
	if _bounce_left <= 0:
		return false
	var next := _find_target(center_pos, bounce_radius, exclude_enemy)
	if not is_instance_valid(next):
		return false
	_bounce_left -= 1
	_bounce_to(next)
	return true


## 从当前位置重新起一条抛物线，飞向下一只僵尸
func _bounce_to(next: Zombie000Base) -> void:
	_umbrella_arc_active = false
	## 跨行：球自己的行属性、渲染层级、影子地面高度都要跟着搬过去，
	## 否则基类的「只能打本行」判定会把新行的目标全部挡掉
	_switch_lane(next.lane)
	if _ground_relay_targets.is_valid():
		global_pos_y_shadow = next.global_position.y
		update_shadow_global_pos()

	target_enemy = next
	## 从这一跳起才瞄头顶（首发仍是基类默认瞄准点，跟西瓜第一发完全一致）
	_aim_at_head = true
	enemy_last_global_pos = get_aim_global_pos(next)

	start_global_pos = global_position
	## ⚠️ 曲线形状保持基类原样（三次贝塞尔，控制点 = 两端中点 + 弧高）。
	## 曾经试过「反解控制点高度」来补偿「两只僵尸重叠时峰顶只有 72%」，
	## 结果 P1 被甩到 190px 高的位置，前半段几乎是竖直冲上去，整条曲线肉眼可见地变形，
	## 所以撤掉。
	## 🔴 两只僵尸几乎重叠时「一个球连着打中两只、中间看不到弹跳」是**有意保留的特色**
	## （用户认可，别再加拦截）。受击框重叠时球刚离开第一只就已经压在第二只的 area 里，
	## area_entered 立刻再结算一次 —— 现状就是设计。
	## 弧高统一取 bounce_arc_height（全行统一，不区分同行/跨行）
	start_control_point = Vector2(
		(start_global_pos.x + enemy_last_global_pos.x) / 2,
		minf(start_global_pos.y, enemy_last_global_pos.y) + bounce_arc_height
	)
	all_time = (start_control_point.distance_to(start_global_pos) + start_control_point.distance_to(enemy_last_global_pos)) / bounce_speed
	current_time = 0.0
	## 换目标了，追踪位移预算归零（基类 reset_aim_tracking）
	reset_aim_tracking()
	## 不能走「被保护伞弹开」那条曲线：那条是固定终点、不追人
	is_bounce_update = false


## 把球搬到 another 行：行属性、z（行 z 是 lane*50+45）、影子的地面高度
func _switch_lane(new_lane: int) -> void:
	if new_lane < 0 or new_lane == lane:
		return
	lane = new_lane
	if _ground_relay_targets.is_valid():
		return
	z_index = lane * 50 + 45
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return
	var rows = game.zombie_manager.all_zombie_rows
	if lane < rows.size():
		global_pos_y_shadow = rows[lane].zombie_create_position.global_position.y
	if is_have_slope:
		update_global_pos_y_shadow_on_have_slope()
	update_shadow_global_pos()


## 从圆内随机挑一只僵尸（不看远近、不看方向）
##
## 🔴 口径与电链 `conduct_electric_chain()` 一致：圆心是**上一只被打中的僵尸的 global_position**，
##    两点同为僵尸原点，同基准 → 上下行天然对称。
##    区别只在于电链按距离选最近的，这里按用户要求改成**圆内纯随机**：
##    半径 `bounce_radius` 内的所有合格目标进池子，`pick_random()` 抽一只。
##    所以球会上下左右乱弹，不会死守本行、也不会总往上偏。
##
## 曾经踩过的坑：拿「球当前位置」当圆心。球命中时停在僵尸头顶（aim = 受击框中心 -20，
## 受击框又在原点上方 50），圆心比僵尸实际位置高一整个身高，于是「到上一行僵尸」恒比
## 「到下一行僵尸」近 70~90px，实战表现就是永远往上弹、只有上面没人了才肯往下。
## [param exclude_enemy]: 刚被打中的那一只，不能原地跳自己（距离 0 会必然命中、原地空转）
func _find_target(center_pos: Vector2, radius: float, exclude_enemy: Character000Base = null) -> Zombie000Base:
	## 跨行以球**当前所在行**为基准（_bounce_to 里会把球搬到命中的那一行），
	## 也就是每一跳都是「当前行 + 上下相邻」，连跳几次就会一路挪过去
	var anchor_lane: int = lane
	## 和电链 `conduct_electric_chain()` 同一个思路：
	## 已经挨过本轮伤害的**不是被排除，而是降权** —— 圈里还有没挨过的就先跳它们；
	## 实在没得选了，才从打过的里随机挑一只，让球不至于因为「都打过了」而提前消散。
	##
	## 🔴 但「挨过」内部还要再分两档（用户 06:29 定的）：
	##    ① fresh —— 本次攻击从头到尾没挨过（含溅射），优先级最高；
	##    ② stale —— 在**更早的弹射**里挨过（`轮次 < _round`），优先级中等；
	##    ③ hot   —— 在**刚刚这一下**里挨过（`轮次 == _round`，含被这次溅射刮到的），最低。
	##    为什么必须拆开：两小撮僵尸时，打完左边会去右边（fresh）；
	##    右边打完时左边已变成 stale、右边自己却是 hot，
	##    这样球就会**跑回左边**，而不是赖在右边那一小撮里内部消化。
	var fresh: Array[Zombie000Base] = []
	var stale: Array[Zombie000Base] = []
	var hot: Array[Zombie000Base] = []
	for z: Zombie000Base in _orb_targets():
		if not is_instance_valid(z):
			continue
		if z == exclude_enemy:
			continue
		if not is_instance_valid(z.hp_component) or z.hp_component.is_death:
			continue
		## 行属性：本行 ± bounce_lane_range
		if is_activate_lane and absi(z.lane - anchor_lane) > bounce_lane_range:
			continue
		if (z.curr_be_attack_status & can_attack_zombie_status) == 0:
			continue
		## 只要在圆内就算合格，远近不参与排序
		if z.global_position.distance_to(center_pos) > radius:
			continue
		var hit_round: int = int(_hit_round.get(z, 0))
		if hit_round == 0:
			fresh.append(z)
		elif hit_round < _round:
			stale.append(z)
		else:
			hot.append(z)
	if not fresh.is_empty():
		return fresh.pick_random()
	if not stale.is_empty():
		return stale.pick_random()
	if not hot.is_empty():
		return hot.pick_random()
	return null


## 球自己所在行的地面 y（只在「砸空、没有僵尸可当圆心」时用来兜底）
func _lane_ground_y(target_lane: int, fallback_y: float) -> float:
	if _ground_relay_targets.is_valid():
		return global_pos_y_shadow
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return fallback_y
	var rows = game.zombie_manager.all_zombie_rows
	if target_lane < 0 or target_lane >= rows.size():
		return fallback_y
	return rows[target_lane].zombie_create_position.global_position.y


## 在 pos 处放一发水花
##
## 基类的 activate_bullet_effect() 会把自己 reparent 到子弹容器再自毁，
## 同一颗子弹只能用一次；弹射要反复出花，所以每次都从模板复制一份新的，
## 模板本身永远保持 hidden、不激活。
func _spawn_splash(pos: Vector2) -> void:
	var parent := get_parent()
	if not is_instance_valid(parent) or not is_instance_valid(bullet_effect):
		return
	var fx: Node2D = bullet_effect.duplicate()
	parent.add_child(fx)
	fx.global_position = pos
	fx.z_index = z_index
	fx.visible = true
	var anim: AnimatedSprite2D = fx.get_node_or_null("SplashAnim") as AnimatedSprite2D
	if anim == null:
		fx.queue_free()
		return
	## 模板停在最后一帧(frame=2)，先拨回 0 再播，避免「同动画名 play() 不重头」直接结束
	anim.frame = 0
	anim.frame_progress = 0.0
	anim.play(&"default")
	anim.animation_finished.connect(fx.queue_free)


## 大招水球（挂了佛光的）命中时，在僵尸脚下涌出一个水漩涡
##
## ⚠️ 只负责「生一个漩涡」：位置、层级。
##    持续伤害 / 挂水在 lotus_vortex.gd 里按 6 个时刻自己结算。
##
## 判据 = 植物出手时给这颗球打的 meta（见 plant_067_lotus_fairy.gd::_attach_buddha_halo）。
## 普攻水球没有这个标记，所以这函数对它们是空的，不会误触发。
##
## 位置用**僵尸节点原点**：僵尸场景的原点就在脚底，
## 所以直接拿它就是「脚下」，不必再借受击框（那个在脚底但 x 偏 -7）或球的位置。
##
## z 固定为 **1**：比场上一切角色（含最上面一行）都低，永远铺在他们脚下。
##
## 为什么不是按行算：漩涡直径 240~300px，行高只有 96，它必然会伸进上下相邻两行。
## 任何「lane*50+偏移」的写法都只能保证压在**某几行**之下，
## 伸到更上面那一行时又浮起来了（曾用 lane*50+5 → 盖住上一行植物僵尸；
## 改成 lane*50−45 只是把边界又挪了一行，顶部那几像素仍会漏）。
##
## 而场上角色最低的有效 z 是 10（第 0 行植物行容器 row*50+10），
## 所以填 1 就永远低于全部角色，不用再逐行推算，也没有「第 0 行算成负数」的边界情况。
## 背景在 CanvasLayerBG（layer −10）、前景草在 CanvasLayerFG（layer 5），
## 都是独立画布层，跟这个 z_index 无关 → 水不会被地面盖住，也不会盖住前景草。
## 格子容器（+10）里是空的 Control/Button，没有可视图元，压在水上也无碍。
## ⚠️ 哪天给格子加了泥土/草地贴图，这条就要重新算。
func _spawn_ultimate_vortex(enemy: Character000Base) -> void:
	if not has_meta(&"ultimate_halo"):
		return
	if not is_instance_valid(enemy):
		return
	var parent := get_parent()
	if not is_instance_valid(parent):
		return
	var fx: LotusVortex = SceneRegistry.LOTUS_VORTEX.instantiate()
	## 🔴 参数必须在 add_child **之前**写好：_ready 里会读它初始化判定，
	##    而 _ready 是 add_child 那一瞬间触发的
	fx.tick_damage = _base_attack_value
	fx.tick_wet_time = wet_time
	fx.tick_damage_source = damage_source
	fx.tick_attack_mask = can_attack_zombie_status
	fx.tick_area_size = wet_area_size
	fx.tick_area_offset = wet_area_offset
	## 几何中心落在哪一行：被吸过来的僵尸全部改判成这一行，
	## 不然它们会带着各自的老行号到处跑（水球隔行乱跳 / 射手看不见它）
	fx.pull_center_lane = enemy.lane
	parent.add_child(fx)
	## 绝对 z：容器（Global.main_game.bullets）本身若带层级，相对值会算歪
	fx.z_as_relative = false
	## 固定压到全场角色之下（详见函数头注释）
	fx.z_index = 1
	fx.global_position = enemy.global_position


## 大招专属：以落点 + `wet_area_offset` 为**中心**画一个 `wet_area_size` 的矩形，框住的僵尸全部挂水
##
## 判定点用**僵尸节点原点**（= 脚底那个点），所以简单比 x / y 就够，
## 不需要算行号，也不会因为僵尸身高、受击框偏移而偏。
##
## ⚠️ 只挂水、不掉血，而且**不往 `_hit_round` 里记**：
##    被水浸了但没挨打的僵尸在球眼里仍然是 fresh，弹射顺序不被这个范围改写。
func _wet_around(enemy: Character000Base) -> void:
	if not has_meta(&"ultimate_halo"):
		return
	if not is_instance_valid(enemy):
		return
	var game: MainGameManager = Global.main_game
	if not is_instance_valid(game) or game.zombie_manager == null:
		return
	var center: Vector2 = enemy.global_position + wet_area_offset
	var half: Vector2 = wet_area_size * 0.5
	if show_wet_area_debug:
		_spawn_wet_area_debug(center)
	for z: Zombie000Base in game.zombie_manager.all_zombies_1d:
		if not is_instance_valid(z):
			continue
		if not is_instance_valid(z.hp_component) or z.hp_component.is_death:
			continue
		if (z.curr_be_attack_status & can_attack_zombie_status) == 0:
			continue
		if absf(z.global_position.x - center.x) > half.x:
			continue
		if absf(z.global_position.y - center.y) > half.y:
			continue
		z.be_wet(wet_time)


## 调试用的蓝色矩形框（纯画线，不参与判定）
func _spawn_wet_area_debug(center: Vector2) -> void:
	var parent := get_parent()
	if not is_instance_valid(parent):
		return
	var box := WetAreaIndicator.new()
	box.area_size = wet_area_size
	parent.add_child(box)
	box.global_position = center


## 落地砸空：在原地出一朵水花然后消散
func _finish_hit(pos: Vector2) -> void:
	_spawn_splash(pos)
	_finish()


## 收尾（只做一次）
func _finish() -> void:
	if _is_finishing:
		return
	_is_finishing = true
	queue_free()
