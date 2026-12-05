extends Plant000Base
class_name Plant067LotusFairy
## 藕花仙子：投手类植物
##
## ── 当前阶段：待机 + 攻击动画 + 抛水球（暂无溅射）──
## 出手流程：AttackComponent 冷却到点 → 发 signal_attack_anim
##   → 本脚本播 8 帧攻击动画，播到第 5 帧调 shoot_bullet()
##   → 组件生成 Bullet020LotusOrb，轨迹完全沿用西瓜投手那套贝塞尔抛物线
##
## 假球用「逐帧表」实现：不做补间、不做插值，第几帧就摆第几组数值，
## 数值全部集中在 FAKE_ORB_FRAMES 里，要挪位置/改大小只改那张表。
##
## 美术：整帧序列 384×256
##   idle   = 待机 72 帧 @12fps 循环（3 个呼吸周期，第三轮眨眼，眨眼在第 60~63 帧）
##   attack = 攻击  8 帧 @12fps 不循环（第 8 帧回到待机姿态，收尾无跳变）
## 两套裁剪框不同（idle 234×255 @ (77,1)、attack 246×255 @ (74,1)），
## 所以是两个 AnimatedSprite2D，各自的 position 按 `-192 + 裁剪起点x` / `-252 + 起点y` 算，
## 保证切到同一个 ArtRoot 坐标下内容完全重合。

const ANIM_IDLE := &"idle"
const ANIM_ATTACK := &"attack"

## 出手帧：攻击 8 帧 @12fps，播到第 5 帧（≈417ms）收掉假球、真子弹接管
const SHOOT_FRAME: int = 5

## ── 假球逐帧表（不做补间，第几帧就取第几项，直接跳过去）──
## 每项 = Vector4(横向偏移, 纵向偏移, 大小比例, 自转角度°)
##   偏移：以假球在场景里的嘴前位置为基准，x 正数=往右，y 正数=往下
##   比例：相对真子弹（1.0 = 44px），0.30 就是真弹的 30%
##   自转：正数=顺时针（Godot rotation 正向），这里是**负值=逆时针**
## 下表 5 项依次对应攻击动画的帧 0~4：
##   帧0  30%，下 30，逆 150°    帧1  55%，下 25，逆 120°
##   帧2  80%，左 6 下 15，逆 90°  帧3  80%，帧2 再右 5 上 10，逆 60°
##   帧4  80%，帧3 再右 5 上 10，逆 30°
##
## 为什么要逆着转：真子弹出生时 rotation = 0（朝右），_ready() 里有一个
## 「1 秒转满一圈」的 tween，攻击动画 12fps → 每帧正好 +30°（顺时针）。
## 所以第 5 帧真球是 0°、第 6 帧是 +30°… 假球要接上第 5 帧那一刻，
## 就得比它「少转一帧」，于是帧4 = -30°、帧3 = -60°、帧2 = -90°…
## 帧4(-30°) → 帧5(0°) → 帧6(+30°)，每帧都稳定 +30°，全程无跳变。
const FAKE_ORB_FRAMES := [
	Vector4(0.0, 30.0, 0.30, -150.0),
	Vector4(0.0, 25.0, 0.55, -120.0),
	Vector4(-6.0, 15.0, 0.80, -90.0),
	Vector4(-1.0, 5.0, 0.80, -60.0),
	Vector4(4.0, -5.0, 0.80, -30.0),
]
## 真子弹每帧自转的角度（1 秒 360° ÷ 攻击动画 12fps），仅用于上面那张表的注释对照
const ORB_SPIN_PER_FRAME_DEG: float = 30.0
## 真子弹的显示大小，也就是表里的「1.0」= 44×44
const FAKE_ORB_BASE_SCALE: float = 0.8

## 种进水盆时整株（含水面装饰）上移的像素数。
## ArtRoot 的父节点 BodyCorrect 是 scale=1，所以这里写 -3 就等于屏幕上的 3px；
## ArtRoot 自身的 scale=0.42 只作用于它的子节点，不影响它自己的 position。
const BASIN_LIFT_PX := 3.0

@onready var anim_idle: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle
@onready var anim_attack: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_attack
## 整株美术的根：水盆里要靠它整体上移，水波/水环是它的子节点，会跟着一起动
@onready var art_root: Node2D = $Body/BodyCorrect/ArtRoot
## ArtRoot 出厂 position（tscn 里是 (0,10)），上移/复位都以它为基准
var _art_root_home_y: float = 0.0
## 水中水波（玩家手绘，384×256 画布，按 idle 的裁剪框 234×255 @ (77,1) 取用）
## 只有当"直接种在水里"时才显示，见 _update_waterline()
@onready var anim_waterline: Sprite2D = $Body/BodyCorrect/ArtRoot/Anim_waterline
## 水盆专用：挖掉植物之后补在水面上的那一圈小水环（同样 384×256 画布、同一个裁剪框）
@onready var anim_waterring: Sprite2D = $Body/BodyCorrect/ArtRoot/Anim_waterring
## 当前绑定了死亡信号的水盆（手套换格 / 盆被打掉时要改绑，见 _bind_basin）
var _bound_basin: Plant000Base = null
## 这一株是不是模仿者复制出来的（由 plant_imitater_update_body() 置位）
var _is_imitater_instance: bool = false
## 纯视觉假球：帧 0~4 顶在嘴前，帧 5 由真子弹接手
@onready var fake_orb: Sprite2D = $Body/BodyCorrect/Fake_orb
@onready var attack_component: AttackComponentPultAnim = $AttackComponent

## 动手前的假球原始位置（嘴前），表里的偏移都以它为基准
var _fake_orb_home_pos := Vector2.ZERO
## 攻击动画正在播（防重入）
var _is_attacking := false
## 这一发的子弹是否已经放出去（防帧信号重复触发）
var _shot_fired := false

## 头顶「距离下一发还剩几秒」的红色倒计时（scripts/debug/debug_cd_counter.gd）。
## 默认关闭 —— 这是调试用的计数器，不能让玩家看见。做冷却调试时在编辑器里勾上即可。
@export var show_debug_cd_counter: bool = false


func _ready() -> void:
	## 🔴 必须在 super() 之前：tscn 里的 ShaderMaterial 是场景级 sub_resource，
	##    `resource_local_to_scene = false`，**同一 PackedScene 的多个实例共用同一个
	##    ShaderMaterial 对象**。而全游戏到处都会实例化这株植物（卡槽预览、手里拿卡、
	##    图鉴、花园…），那些实例的 `plant_cell` 为空 → `_update_waterline()` 里
	##    in_basin = false → 把**共享材质**的 mask_enabled 关掉，正在水盆里那株的
	##    差集当场失效（表现为"过一会儿泥土又长回来了"），手套重放一次只是把参数
	##    又打开，撑不了多久。所以每个实例先把自己的材质复制一份，再谈开关。
	_make_material_unique()
	## ArtRoot 出厂位置也在这里取：父类 _ready 不碰它，但先取总归安全
	if is_instance_valid(art_root):
		_art_root_home_y = art_root.position.y
	## ⚠️ 必须在 super() 之前取：父类 _ready 会走到 ready_norm → _reset_to_idle，
	##    那里会用 _fake_orb_home_pos 复位假球。若此时它还是 (0,0)，
	##    会把 tscn 里的嘴前位置 (-9,-54) 直接覆盖掉。
	if is_instance_valid(fake_orb):
		_fake_orb_home_pos = fake_orb.position
	super()
	## AttackComponent 是子节点，_ready 早于本节点，此时信号可用
	if is_instance_valid(attack_component):
		if not attack_component.signal_attack_anim.is_connected(_play_attack):
			attack_component.signal_attack_anim.connect(_play_attack)
	if is_instance_valid(anim_attack):
		## 非循环动画播完才发这个信号
		if not anim_attack.animation_finished.is_connected(_on_attack_anim_finished):
			anim_attack.animation_finished.connect(_on_attack_anim_finished)
		## 每翻一帧发一次：假球跟着帧号硬切，不需要计时器，天生和动画同步
		if not anim_attack.frame_changed.is_connected(_on_attack_frame_changed):
			anim_attack.frame_changed.connect(_on_attack_frame_changed)
	## 自己死了要把水波 / 水环收掉（它们是挂在体外的装饰，不随 Body 一起隐藏）
	if not signal_character_death.is_connected(_on_self_death_hide_water):
		signal_character_death.connect(_on_self_death_hide_water)
	## 【临时调试】头顶冷却倒计时（用完删这行 + scripts/debug/debug_cd_counter.gd）
	## 默认不挂：玩家不该看到这个红色数字，只有调冷却时手动勾 show_debug_cd_counter
	if show_debug_cd_counter:
		_debug_attach_cd_counter()


## 【临时调试】头顶冷却倒计时挂载
func _debug_attach_cd_counter() -> void:
	var script := load("res://scripts/debug/debug_cd_counter.gd")
	if script != null:
		var dbg: Node2D = script.new()
		dbg.attach(self)


## 正常出战 / 图鉴 / 花园 —— 都从待机开始
func ready_norm():
	super()
	_reset_to_idle()
	_update_waterline()


## ── 水面表现：水波 / 水盆差集 ─────────────────────────────
## 判定口径：`curr_condition & 8` = 当前格子地形含水。
##   莲叶会把水的位翻成 16，所以莲叶上天然为 false（且她现在也种不上莲叶）。
## 两种水面，两套画法：
##   · 直接种在水里 → 显示 `Anim_waterline`（玩家手绘的水波2），贴在脚下
##   · 种在水盆里   → 水盆自带水面美术，水波2 只当**遮罩**用：
##                    把植物在遮罩区内的像素整块挖掉（差集），水波2 自己不出图；
##                    再在挖出来的缺口上补 `Anim_waterring`（玩家手绘的水环）
##   · 草地 / 花盆 / 屋顶 / 图鉴 / 花园 → 都不显示（图鉴与花园没有 plant_cell）
func _update_waterline() -> void:
	if not is_instance_valid(anim_waterline):
		return
	var in_water := is_instance_valid(plant_cell) and (plant_cell.curr_condition & 8) != 0
	var basin := _get_water_basin()
	## 换盆 / 盆没了都要改绑，否则盆被打掉时没人通知我们重算
	_bind_basin(basin)
	var in_basin := in_water and basin != null
	## 模仿者：Body 那套会反复把子节点的 use_parent_material 设回 true，
	## 所以每次重算水面状态时顺手再压一次（幂等，代价可忽略）
	if _is_imitater_instance:
		_apply_imitater_gray_to_art()
	## 水盆：水波2 不画，只拿它去挖植物；挖出来的缺口用水环补上
	anim_waterline.visible = in_water and not in_basin
	if is_instance_valid(anim_waterring):
		anim_waterring.visible = in_basin
	_set_water_clip(in_basin)
	## 水盆里整株上移 3px：盆口会吃掉一截茎干，抬起来才看得见根
	_apply_basin_lift(in_basin)


## 模仿者（`plant_000_base.plant_imitater_update_body → body_character.imitater_update_material`）
## 会给 Body 挂灰度材质，并把 Body 下所有子节点设成 `use_parent_material = true`。
## 那个开关会让人**无视精灵自己的材质**，遮罩当场失效 —— 所以在它跑完之后，
## 立刻把两个精灵改回"用自己的材质"，并把灰度搬进本 shader（`imitater_enabled`）。
## 这样灰调和挖洞能同时成立，且只影响这一株，不动全局 `imitater.tres`。
func plant_imitater_update_body() -> void:
	super()
	_is_imitater_instance = true
	_apply_imitater_gray_to_art()


## 让 idle / attack 用自己的材质（含灰度），不跟随 Body 的模仿者材质
## 幂等：可以在任何认为被改动过之后重新调一次
func _apply_imitater_gray_to_art() -> void:
	for sprite in [anim_idle, anim_attack]:
		if not is_instance_valid(sprite):
			continue
		sprite.use_parent_material = false
		var mat := sprite.material as ShaderMaterial
		if mat != null and not mat.get_shader_parameter(&"imitater_enabled"):
			mat.set_shader_parameter(&"imitater_enabled", true)


## 水盆里整株上移（含 Anim_idle / Anim_attack / 水波 / 水环，它们都是 ArtRoot 的子节点）
func _apply_basin_lift(on: bool) -> void:
	if not is_instance_valid(art_root):
		return
	art_root.position.y = _art_root_home_y - (BASIN_LIFT_PX if on else 0.0)


## 把两个精灵的遮罩材质各复制一份，断开「同场景所有实例共用一个材质」的绑定。
## 不复制的话，任何别的实例（图鉴/花园/卡槽预览）调一次 _update_waterline()
## 就会把水盆里这株的 mask_enabled 一起关掉。
func _make_material_unique() -> void:
	for sprite in [anim_idle, anim_attack]:
		if not is_instance_valid(sprite):
			continue
		var mat := sprite.material as ShaderMaterial
		if mat != null:
			sprite.material = mat.duplicate()


## 脚下（Down 位）的水盆 063，没有就返回 null
## 用节点类型判而不是用地形位判：水格和水盆的 curr_condition 都是 9，位运算分不开。
func _get_water_basin() -> Plant000Base:
	if not is_instance_valid(plant_cell):
		return null
	var down_plant: Plant000Base = plant_cell.plant_in_cell[Global.PlacePlantInCell.Down]
	if is_instance_valid(down_plant) and down_plant is Plant063WaterBasin:
		return down_plant
	return null


## 改绑水盆的死亡信号：盆被打掉时 `curr_condition` 会退回草地（3），
## 不重算的话遮罩和水环会一直挂在她身上（表现为"盆没了但人还是被挖了个洞"）。
func _bind_basin(basin: Plant000Base) -> void:
	if _bound_basin == basin:
		return
	if is_instance_valid(_bound_basin) and _bound_basin.signal_character_death.is_connected(_on_basin_state_changed):
		_bound_basin.signal_character_death.disconnect(_on_basin_state_changed)
	_bound_basin = basin
	if is_instance_valid(basin) and not basin.signal_character_death.is_connected(_on_basin_state_changed):
		basin.signal_character_death.connect(_on_basin_state_changed)


## 盆死了：延到帧末再判 —— 盆的 `character_death()` 里要先走完地形回退，
## 当场读 `curr_condition` 可能还是 9。
func _on_basin_state_changed() -> void:
	call_deferred("_update_waterline")


## 开关「差集」遮罩：遮罩区内的植物像素整块挖掉，alpha 置 0
## 两个精灵各有一份材质，因为裁剪框起点不同（idle 77 / attack 74）
func _set_water_clip(on: bool) -> void:
	for sprite in [anim_idle, anim_attack]:
		if not is_instance_valid(sprite):
			continue
		## 模仿者（`body_character.imitater_update_material()`）和僵尸出土那套
		## （`body_mask_start()`）会把 Body 的子节点全设成 `use_parent_material = true`，
		## 那会让精灵**无视自己的材质**，差集当场失效。
		## 这里差集优先：强制用回自己的材质。代价是模仿者复制出来的这株在水盆里
		## 会丢掉模仿者的灰绿调色（否则就得放弃挖洞，二选一）。
		if on and sprite.use_parent_material:
			sprite.use_parent_material = false
		var mat := sprite.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"mask_enabled", on)


## 自己死了：水波和水环都是挂在体外的装饰，别让它留在原地飘着
func _on_self_death_hide_water() -> void:
	if is_instance_valid(anim_waterline):
		anim_waterline.visible = false
	if is_instance_valid(anim_waterring):
		anim_waterring.visible = false
	_set_water_clip(false)


## 手套把它挪到新格子：重新判一次（plant_cell 已是新格子）
func on_move_to_new_plant_cell(_old_plant_cell: PlantCell, _new_plant_cell: PlantCell):
	_update_waterline()


## 初始化正常出战角色信号连接
## 🔴 必须实现：父类 Plant000Base 的 ready_norm() 会调到这个钩子，原版投手
##    （西瓜 plant_040、玉米 plant_035…）都在这里把冷却计时器接到速度信号上。
##    漏掉的后果不是「不攻击」，而是「攻击节奏和别人不一样」：
##    每株植物出生时 init_random_speed() 会随机一个 0.9~1.1 的出手速度因子，
##    西瓜的冷却会变成 attack_cd / 因子（比如 3.0/1.047 = 2.87s），
##    而藕花仙子永远按 attack_cd 原值 3.0s 走。单看一只察觉不到，
##    并排种上几十秒就会彻底错开，表现为「莲藕越来越跟不上西瓜」。
##    例外挂「冰冻减速时冷却也变慢」也是这条信号。
func ready_norm_signal_connect():
	super()
	if is_instance_valid(attack_component):
		var c := attack_component.owner_update_speed
		if not signal_update_speed.is_connected(c):
			signal_update_speed.connect(c)


# ──────────────────────────────────────────────────────────────
# 施肥大招：立即完整演一次普攻（不额外加伤害，先把流程跑通）
# ──────────────────────────────────────────────────────────────
## 攻击动画一整段的时长：8 帧 @12fps ≈ 0.667s，留一点收尾余量
const ATTACK_ANIM_LENGTH: float = 0.72

## ── 大招子弹的佛光 ──
## 复用 scripts/character/components/buddha_halo_component/（坚果墙那套三层佛光：
## 彩虹窄环脉冲 + 常驻彩虹环 + 金色放射光线），只是把尺寸缩到适配 44px 水球。
## 尺寸不是拍脑袋，是按贴图实测的可见半径反推（见 scratch 里的测量）：
##   buddha_halo1.0.png   512²，可见环半径 157.4~227.2
##   buddha_halo_narrow.png 512²，可见环半径 164.9~215.5
## 水球渲染半径约 20.5px。常驻彩虹环外半径 = 227.2 × 0.14 ≈ 31.8px（球的 1.55 倍）。
## ⚠️ 尺寸是用户在 0.10 / 0.115 / 0.12 / 0.13 / 0.15 之间一格一格试出来的，0.14 定稿。
##    此时常驻环外沿 31.8 < 金色光线 33.6 < 脉冲环 40.9，三层还分得开，
##    但常驻环与金光只差 1.8px，金色基本被它压住、只剩环缝里一点。
## 🔴 再往大调要同步抬 `HALO_PULSE_SCALE_MAX`，否则脉冲环会被常驻环包住、看不出扩张。
const HALO_BASE_SCALE: float = 0.14
## 金色放射光线：贴图 1024²，可见半径 336px，所以外半径 = 336 × scale。
## 0.10 → 外半径 33.6px，夹在常驻环（31.8）与脉冲环（40.9）之间，金光从环缝里露出来。
## 🔴 不能超过脉冲环（40.9）：一旦越过，整组佛光就变成「一圈很长的金色光线」，把两道彩虹全盖住。
const HALO_RAYS_SCALE: float = 0.10
## 窄环脉冲（两道彩虹的分工，别搞反）：
##   常驻环 = 紧贴球体、只露一圈；
##   脉冲环 = 从球体内部往外顶，最终露在常驻环外侧，成为最外那圈彩色。
## pulse_max 0.19 → 外半径 40.9px，是球半径的 2.0 倍；内沿 31.3px 落在常驻环外沿（31.8）之内 0.5px，
## 等于正好接在常驻环外沿上，扩张到位后能读成一圈独立完整的彩色窄环。
## 🔴 上限参考：0.32（3.4 倍球）就是用户说的「环好大」；0.135（1.3 倍）又被说「太小」。
##    2 倍左右是实测下来既不散、又有存在感的一档。
const HALO_PULSE_SCALE_MIN: float = 0.07
const HALO_PULSE_SCALE_MAX: float = 0.19
const HALO_PULSE_ALPHA: float = 1.0
## 两层彩虹的亮度增益。512² 的贴图缩到 60~70px 时，环带上的紫/绿/黄被插值洗淡，
## 结果看着更像「一层白黄光」而不是彩虹。乘 1.25 把颜色拉回来，再高就发白过曝。
const HALO_LAYER_BRIGHTNESS: float = 1.25
## 峰值保持比例：0.45 表示升满后一直保持到 0.375s（=0.5×0.75）才开始淡出。
## 不设这个的话，脉冲在球体内时最亮、推到球外时只剩两成透明度，
## 用户看到的永远是「一圈糊影」，不是一圈完整的彩色窄环。
const HALO_PULSE_HOLD_RATIO: float = 0.45
## duration 必须 < interval：两批 tween 抢同一批属性会让光环抖动。
## 🔴 口径：用户说的「1.2 倍 / 1.4 倍 / 1.5 倍」= **相对佛光组件原速（1.2s / 0.7s，坚果墙那套）的倍率**。
##    提速 1.5 倍 → 整个节奏等比除 1.5：interval 1.2/1.5 = 0.8，duration 0.7/1.5 ≈ 0.467。
## 水球飞行时长（为什么是这个量级）：弧长 / 速度，控制点在两端中点上方 500
## （parabola_height），速度 600（写在父场景 bullet_000_parabola_base.tscn，
## 不是脚本默认的 300）→ T = 2×√((水平距离/2)² + 500²) / 600 ≈ 1.67s（贴脸）~ 2.1s（隔几格）。
## 校验 0.8/0.467：0~0.467、0.8~1.267 两次完整；第三次 1.6 起头，贴脸（T=1.67）只剩 0.07s 一瞬。
## 调参史：0.55/0.50 太慢；0.36/0.30 太快；0.46/0.38 三次起头、后两次被截断；1.2/0.7 只闪一次；
##         1.4 倍速（0.857/0.5）仍嫌不够快。
const HALO_PULSE_INTERVAL: float = 0.8
const HALO_PULSE_DURATION: float = 0.467
## 本发子弹是否来自大招（决定要不要挂佛光），每次出手后自动复位
var _is_ultimate_shot := false


func has_ultimate() -> bool:
	return true


## 施肥：不等冷却，立刻锁目标 + 播攻击动画 + 第 5 帧吐真水球
##
## ⚠️ 不能直接调 AttackComponentPultAnim._on_attack_cd_timer_timeout()：
##    那个函数第一行就 attack_cd_timer.start(重抽间隔)，会把冷却计时器重新点着。
##    植物前方没僵尸时 attack_end() 本来是 stop 掉的，一旦被大招点着，
##    timer 就会一直空转，等僵尸真的走进来反而不走 attack_start() 的「立即打首发」，
##    而是要干等一个完整冷却——手感会明显变木。
##    所以这里只借用它的两个字段（last_target_enemy / last_target_enemy_global_pos）
##    和 signal_attack_anim，冷却计时器一根手指都不碰。
func _on_fertilizer_ultimate() -> void:
	if not is_instance_valid(attack_component):
		_end_ultimate()
		return
	var comp := attack_component
	## 上一次攻击还没演完：先等它播完，否则 _play_attack() 会被 _is_attacking 拦掉，
	## 这一次施肥就空放了（只剩粒子和高亮）。
	## 用 create_timer(process_always=true)：软暂停下动画帧不推进，只有计时器还会走，
	## 这样至少不会卡在 _is_in_ultimate 里出不来、导致再也施肥不了。
	if _is_attacking:
		await get_tree().create_timer(ATTACK_ANIM_LENGTH, true).timeout
		if not is_instance_valid(self) or not is_instance_valid(comp):
			return
	## 找目标。前方没有僵尸就只演高亮 + 粒子，不发射空弹（和普攻一致）
	var enemy = null
	if is_instance_valid(comp.detect_component):
		enemy = comp.detect_component.update_first_enemy()
	if not is_instance_valid(enemy):
		await get_tree().create_timer(0.4, true).timeout
		_end_ultimate()
		return
	## 这 0.7 秒里若冷却正好到点，会额外补一发，看起来像连发两发——先把冷却冻住
	var cd_timer: Timer = comp.attack_cd_timer
	var cd_was_running := not cd_timer.is_stopped()
	if cd_was_running:
		cd_timer.paused = true
	## 落点口径与普攻完全一致：受击框中心再上抬 20px（打身体而不是脚）
	comp.last_target_enemy = enemy
	comp.last_target_enemy_global_pos = enemy.hurt_box_component.global_position + Vector2(0, -20)
	## 发信号 → 本脚本 _play_attack() 播动画 → 第 5 帧 shoot_bullet()
	## 先打上「这发是大招弹」的标记，_shoot_bullet() 出手时读到它就挂佛光
	_is_ultimate_shot = true
	comp.signal_attack_anim.emit()
	await get_tree().create_timer(ATTACK_ANIM_LENGTH, true).timeout
	## 恢复冷却（沿用冻结前的进度，不重新计时）
	if cd_was_running and is_instance_valid(comp) and not comp.attack_cd_timer.is_stopped():
		comp.attack_cd_timer.paused = false
	_end_ultimate()


## 回图鉴里的展示态
func ready_show():
	super()
	_reset_to_idle()
	_update_waterline()


func ready_garden():
	super()
	_reset_to_idle()
	_update_waterline()


## 回到待机：隐藏攻击帧、显示待机帧、假球复位
func _reset_to_idle() -> void:
	_is_attacking = false
	_shot_fired = false
	## 兜底：大招标记没被 _shoot_bullet() 消费掉（比如动画被打断）就别留着，
	## 否则下一次普通攻击的子弹会莫名其妙带佛光
	_is_ultimate_shot = false
	if is_instance_valid(anim_attack):
		anim_attack.visible = false
	if is_instance_valid(fake_orb):
		fake_orb.visible = false
		fake_orb.position = _fake_orb_home_pos
		fake_orb.scale = Vector2.ONE * FAKE_ORB_BASE_SCALE
		## 上一发停在帧4 的 -30°，回待机要摆正，否则下一次第 0 帧会从残角起跳
		fake_orb.rotation = 0.0
	if is_instance_valid(anim_idle):
		anim_idle.visible = true
	_play_idle()


func _play_idle() -> void:
	if not is_instance_valid(anim_idle):
		return
	## autoplay 已经会播，这里兜一层：图鉴里 duplicate 出来的实例不带 autoplay
	if anim_idle.animation != ANIM_IDLE:
		anim_idle.play(ANIM_IDLE)
	elif not anim_idle.is_playing():
		anim_idle.play(ANIM_IDLE)


## 攻击组件说该出手了：播一次攻击动画，第 0 帧就把假球摆出来
func _play_attack() -> void:
	if _is_attacking or not is_instance_valid(anim_attack):
		return
	_is_attacking = true
	_shot_fired = false
	if is_instance_valid(anim_idle):
		anim_idle.visible = false
	anim_attack.visible = true
	anim_attack.play(ANIM_ATTACK)
	## play() 若本来就是第 0 帧，frame_changed 不会发，这里手动摆一次兜底
	_apply_fake_orb_frame(0)


## 动画翻页：按当前帧号取表里那一组数值，硬切假球；到出手帧就交给真子弹
func _on_attack_frame_changed() -> void:
	if not _is_attacking:
		return
	var frame := anim_attack.frame
	if frame < FAKE_ORB_FRAMES.size():
		_apply_fake_orb_frame(frame)
	## 用 >= 兜底：万一某帧被跳过去，也不会漏掉出手
	if frame >= SHOOT_FRAME and not _shot_fired:
		_shot_fired = true
		if is_instance_valid(fake_orb):
			fake_orb.visible = false
		_shoot_bullet()


## 出手：普通子弹直接发；大招那一发额外给子弹挂佛光
##
## 佛光要挂在「刚生成的这颗」子弹上，而 shoot_bullet() 是同步 add_child 的，
## 所以出手前记下容器子节点数，出手后只处理新增的那几个——
## 这样绝不会误伤到同一帧里别的植物发出的水球。
func _shoot_bullet() -> void:
	if not is_instance_valid(attack_component):
		return
	if not _is_ultimate_shot:
		attack_component.shoot_bullet()
		return
	_is_ultimate_shot = false
	var container: Node2D = attack_component.bullets
	## 容器在 shoot_bullet() 里才惰性赋值，先探一次好记下标；探不到就退化成「全扫一遍」
	var start_index := container.get_child_count() if is_instance_valid(container) else 0
	attack_component.shoot_bullet()
	if not is_instance_valid(container):
		container = attack_component.bullets
	if not is_instance_valid(container):
		return
	for i in range(start_index, container.get_child_count()):
		var child := container.get_child(i)
		if child is Bullet020LotusOrb:
			_attach_buddha_halo(child)


## 给一颗水球挂上三层佛光
## 参数都写死在这里，不改公共组件；改尺寸/节奏只动上面三个常量（还有下面几行）
func _attach_buddha_halo(orb: Node2D) -> void:
	if not is_instance_valid(orb) or orb.has_meta(&"ultimate_halo"):
		return
	orb.set_meta(&"ultimate_halo", true)
	var halo := BuddhaHaloComponent.new()
	## 水球是 44px 的小球，佛光要正对球心，不能像植物那样上抬 40px
	halo.offset = Vector2.ZERO
	halo.base_scale = HALO_BASE_SCALE
	halo.pulse_scale_min = HALO_PULSE_SCALE_MIN
	halo.pulse_scale_max = HALO_PULSE_SCALE_MAX
	halo.pulse_peak_alpha = HALO_PULSE_ALPHA
	halo.pulse_hold_ratio = HALO_PULSE_HOLD_RATIO
	halo.layer_brightness = HALO_LAYER_BRIGHTNESS
	halo.rays_scale = HALO_RAYS_SCALE
	halo.rays_offset_y = 0.0
	## 15 秒一圈对植物合适，对飞不到 2 秒的子弹等于不转，这里加快到 6 秒
	halo.rotation_period = 6.0
	## 脉冲 = 组件原速 1.5 倍（0.8s / 0.467s 等比缩放），水球飞一趟 1.67~2.1s
	halo.pulse_interval = HALO_PULSE_INTERVAL
	halo.pulse_duration = HALO_PULSE_DURATION
	halo.halo_z_index = -1
	## 子弹本体是 Body 子节点在自转，佛光是它的兄弟节点，不会被带着甩
	orb.add_child(halo)


## 把假球直接摆到第 frame 帧的固定位置、大小和朝向（无过渡）
func _apply_fake_orb_frame(frame: int) -> void:
	if not is_instance_valid(fake_orb):
		return
	var cfg: Vector4 = FAKE_ORB_FRAMES[frame]
	fake_orb.visible = true
	fake_orb.scale = Vector2.ONE * FAKE_ORB_BASE_SCALE * cfg.z
	fake_orb.position = _fake_orb_home_pos + Vector2(cfg.x, cfg.y)
	## 表里存的是度数、逆时针为负，直接转弧度
	fake_orb.rotation = deg_to_rad(cfg.w)


## 攻击动画播完，回到待机
func _on_attack_anim_finished() -> void:
	if not _is_attacking:
		return
	_reset_to_idle()


# ──────────────────────────────────────────────────────────────
# 下一步（可选）
#
# 1. 溅射：西瓜是 SpatterComponent（sum 574 / 每格 1~26），水球目前单发单体 40。
#    要溅射就照 bullet_012_melon.gd 加一个 SpatterComponent，注意 super() 之后
#    要自己 push_damage_source，否则溅射伤害会记成「其他」。
# 2. 元素反应：现在是 Water + be_wet(8s)，水+冰会走 _try_freeze_reaction()。
# 3. 命中音效已定：子弹场景里 type_bullet_SFX 置 0（Null，不再播西瓜的 melonimpact），
#    改由 bullet_020_lotus_orb.gd 的 attack_once() 播玉露水爆的 water_bomb（0 dB）。
# ──────────────────────────────────────────────────────────────
