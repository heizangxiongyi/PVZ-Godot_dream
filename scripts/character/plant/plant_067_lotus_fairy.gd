extends Plant000Base
class_name Plant067LotusFairy
## 藕花仙子：投手类植物
##
## ── 当前阶段：待机循环 + 攻击动画（无子弹、无伤害）──
## 攻击只播 8 帧出手动画，播完回到待机。子弹和伤害留到下一步。
##
## 美术：整帧序列 384×256
##   idle   = 待机 72 帧 @12fps 循环（3 个呼吸周期，第三轮眨眼）
##   attack = 攻击  8 帧 @12fps 不循环（第 8 帧回到待机姿态，收尾无跳变）
## 两套裁剪框不同（idle 234×255 @ (77,1)、attack 246×255 @ (74,1)），
## 所以是两个 AnimatedSprite2D，各自的 position 按 `-192 + 裁剪起点x` / `-252 + 起点y` 算，
## 保证切到同一个 ArtRoot 坐标下内容完全重合。

const ANIM_IDLE := &"idle"
const ANIM_ATTACK := &"attack"

@onready var anim_idle: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle
@onready var anim_attack: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_attack
@onready var attack_component: AttackComponentAnimOnly = $AttackComponent

## 攻击动画正在播（防重入）
var _is_attacking := false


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
	if is_instance_valid(anim_attack):
		anim_attack.visible = false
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


## 攻击组件说该出手了：播一次攻击动画
func _play_attack() -> void:
	if _is_attacking or not is_instance_valid(anim_attack):
		return
	_is_attacking = true
	if is_instance_valid(anim_idle):
		anim_idle.visible = false
	anim_attack.visible = true
	anim_attack.play(ANIM_ATTACK)


## 攻击动画播完，回到待机
func _on_attack_anim_finished() -> void:
	if not _is_attacking:
		return
	_reset_to_idle()


# ──────────────────────────────────────────────────────────────
# 下一步：接子弹和伤害
#
# 1. 子弹：extends Bullet000ParabolaBase（抛物线），参考 bullet_012_melon.gd。
#    西瓜溅射走 SpatterComponent，注意 super() 之后要自己 push_damage_source，
#    否则溅射伤害会记成「其他」。
# 2. 出手点：在 Body/BodyCorrect 下加 Marker2D 放在花心前方，
#    在 _play_attack() 里按帧号或延时 instantiate。
# 3. 攻击节奏：目前 AttackComponent.attack_cd = 3.0（同西瓜投手），
#    只播动画看不出手感，接子弹时一起定。
# ──────────────────────────────────────────────────────────────
