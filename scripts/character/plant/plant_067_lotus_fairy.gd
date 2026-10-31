extends Plant000Base
class_name Plant067LotusFairy
## 藕花仙子：投手类植物
##
## ── 当前阶段：待机 + 攻击动画 + 抛水球（暂无溅射）──
## 出手流程：AttackComponent 冷却到点 → 发 signal_attack_anim
##   → 本脚本播 8 帧攻击动画，并在第 4 帧（花瓣张到最大）调 shoot_bullet()
##   → 组件生成 Bullet020LotusOrb，轨迹完全沿用西瓜投手那套贝塞尔抛物线
##
## 美术：整帧序列 384×256
##   idle   = 待机 72 帧 @12fps 循环（3 个呼吸周期，第三轮眨眼，眨眼在第 60~63 帧）
##   attack = 攻击  8 帧 @12fps 不循环（第 8 帧回到待机姿态，收尾无跳变）
## 两套裁剪框不同（idle 234×255 @ (77,1)、attack 246×255 @ (74,1)），
## 所以是两个 AnimatedSprite2D，各自的 position 按 `-192 + 裁剪起点x` / `-252 + 起点y` 算，
## 保证切到同一个 ArtRoot 坐标下内容完全重合。

const ANIM_IDLE := &"idle"
const ANIM_ATTACK := &"attack"

## 出手帧：攻击 8 帧 @12fps，第 4 帧花瓣张到最大、把水球吐出去（3/12 ≈ 0.25 秒）
const SHOOT_DELAY: float = 0.25

## ── 假球（纯视觉）三档大小 ──────────────────────────────
## 基准 = 真子弹的显示大小（scale 0.8，即 44×44）
##   编号 0（0 ms，起播）      当前 × 0.30 → scale 0.24（16.5 px）
##   编号 1（+83 ms）          当前 × 0.55 → scale 0.44（24.2 px）
##   编号 2（+167 ms）         当前 × 0.80 → scale 0.64（35.2 px）
##   编号 3（+250 ms）         收掉假球，真子弹以 scale 0.80（44 px）接管
const FAKE_ORB_BASE_SCALE: float = 0.8
const FAKE_ORB_RATIO_0: float = 0.30
const FAKE_ORB_RATIO_1: float = 0.55
const FAKE_ORB_RATIO_2: float = 0.80
## 攻击动画 12fps → 每一帧持续 1/12 秒
const ATTACK_FRAME_TIME: float = 1.0 / 12.0

@onready var anim_idle: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle
@onready var anim_attack: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_attack
## 纯视觉假球：攻击动画第 0~2 帧顶在嘴前，第 3 帧由真子弹接管（同位置同大小）
@onready var fake_orb: Sprite2D = $Body/BodyCorrect/Fake_orb
@onready var attack_component: AttackComponentPultAnim = $AttackComponent

## 攻击动画正在播（防重入）
var _is_attacking := false
## 假球的缩放 tween（重复攻击时先 kill 旧的）
var _fake_orb_tween: Tween


func _ready() -> void:
	super()
	## AttackComponent 是子节点，_ready 早于本节点，此时信号可用
	if is_instance_valid(attack_component):
		if not attack_component.signal_attack_anim.is_connected(_play_attack):
			attack_component.signal_attack_anim.connect(_play_attack)
	if is_instance_valid(anim_attack):
		## 非循环动画播完才发这个信号
		if not anim_attack.animation_finished.is_connected(_on_attack_anim_finished):
			anim_attack.animation_finished.connect(_on_attack_anim_finished)


## 正常出战 / 图鉴 / 花园 —— 都从待机开始
func ready_norm():
	super()
	_reset_to_idle()


func ready_show():
	super()
	_reset_to_idle()


func ready_garden():
	super()
	_reset_to_idle()


## 回到待机：隐藏攻击帧、显示待机帧
func _reset_to_idle() -> void:
	_is_attacking = false
	if _fake_orb_tween != null and _fake_orb_tween.is_valid():
		_fake_orb_tween.kill()
	if is_instance_valid(anim_attack):
		anim_attack.visible = false
	if is_instance_valid(fake_orb):
		fake_orb.visible = false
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


## 攻击组件说该出手了：播一次攻击动画，播到出手帧再抛水球
func _play_attack() -> void:
	if _is_attacking or not is_instance_valid(anim_attack):
		return
	_is_attacking = true
	if is_instance_valid(anim_idle):
		anim_idle.visible = false
	anim_attack.visible = true
	anim_attack.play(ANIM_ATTACK)
	## 第 0 帧就把假球摆出来（纯视觉，不飞），撑住「嘴里先有水」这一段
	if is_instance_valid(fake_orb):
		fake_orb.visible = true
		_start_fake_orb_grow()
	_shoot_on_release_frame()


## 假球按攻击动画的帧节奏从 30% 长到 80%
## 位置、旋转都不动，只改 scale，所以不影响真子弹的出生点和抛物线
func _start_fake_orb_grow() -> void:
	if _fake_orb_tween != null and _fake_orb_tween.is_valid():
		_fake_orb_tween.kill()
	fake_orb.scale = Vector2.ONE * FAKE_ORB_BASE_SCALE * FAKE_ORB_RATIO_0
	_fake_orb_tween = create_tween()
	_fake_orb_tween.tween_property(
		fake_orb, "scale",
		Vector2.ONE * FAKE_ORB_BASE_SCALE * FAKE_ORB_RATIO_1,
		ATTACK_FRAME_TIME
	)
	_fake_orb_tween.tween_property(
		fake_orb, "scale",
		Vector2.ONE * FAKE_ORB_BASE_SCALE * FAKE_ORB_RATIO_2,
		ATTACK_FRAME_TIME
	)


## 等动画走到出手帧，再让组件抛子弹
## process_always 传 false：软暂停时这一小段也跟着停，恢复后继续
func _shoot_on_release_frame() -> void:
	await get_tree().create_timer(SHOOT_DELAY, false).timeout
	if not is_instance_valid(self) or not _is_attacking:
		return
	## 真子弹在同位置、同大小生成，同帧收掉假球，视觉上是同一颗球
	if is_instance_valid(fake_orb):
		fake_orb.visible = false
	if is_instance_valid(attack_component):
		attack_component.shoot_bullet()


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
