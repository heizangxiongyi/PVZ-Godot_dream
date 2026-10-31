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

@onready var anim_idle: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle
@onready var anim_attack: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_attack
## 纯视觉假球：帧 0~4 顶在嘴前，帧 5 由真子弹接手
@onready var fake_orb: Sprite2D = $Body/BodyCorrect/Fake_orb
@onready var attack_component: AttackComponentPultAnim = $AttackComponent

## 动手前的假球原始位置（嘴前），表里的偏移都以它为基准
var _fake_orb_home_pos := Vector2.ZERO
## 攻击动画正在播（防重入）
var _is_attacking := false
## 这一发的子弹是否已经放出去（防帧信号重复触发）
var _shot_fired := false


func _ready() -> void:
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
	## 【临时调试】头顶冷却倒计时（用完删这行 + scripts/debug/debug_cd_counter.gd）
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


func ready_garden():
	super()
	_reset_to_idle()


## 回到待机：隐藏攻击帧、显示待机帧、假球复位
func _reset_to_idle() -> void:
	_is_attacking = false
	_shot_fired = false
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
		if is_instance_valid(attack_component):
			attack_component.shoot_bullet()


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
# 3. 命中音效目前借西瓜的 melonimpact（type_bullet_SFX = 5），
#    要换成水声就改子弹场景里那一行，或加 SoundManager.TypeBulletSFX。
# ──────────────────────────────────────────────────────────────
