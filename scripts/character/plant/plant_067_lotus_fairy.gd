extends Plant000Base
class_name Plant067LotusFairy
## 藕花仙子：投手类植物
##
## ── 第一步（当前）：只装待机动画，不做攻击、不发射子弹 ──
## 现在它就是一个能种进地里、会呼吸的植物。攻击部分（投手动效 + 抛物线子弹）
## 留到下一步，接入点和样板见文末注释。
##
## 美术：整帧序列 384×256，72 帧待机（3 个呼吸周期）@12fps 循环
## 帧资源：animation/character/plant/067_lotus_fairy/LotusFairy_frames.tres

const ANIM_IDLE := &"idle"

@onready var anim_sprite: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle


## 正常出战 / 图鉴 / 花园 —— 三种初始化都只需要循环播待机
func ready_norm():
	super()
	_play_idle()


func ready_show():
	super()
	_play_idle()


func ready_garden():
	super()
	_play_idle()


func _play_idle() -> void:
	if not is_instance_valid(anim_sprite):
		return
	## autoplay 已经会播，这里兜一层：图鉴里 duplicate 出来的实例不带 autoplay
	if anim_sprite.animation != ANIM_IDLE:
		anim_sprite.play(ANIM_IDLE)
	elif not anim_sprite.is_playing():
		anim_sprite.play(ANIM_IDLE)


# ──────────────────────────────────────────────────────────────
# 下一步：接攻击（参照 plant_040_melon_pult / plant_061_fire_melon_pult）
#
# 1. 场景加子节点 AttackComponent（Node2D）：
#      script = component_attack_bullet_pult_base.gd
#      attack_cd = 3.0
#      attack_bullet_type = Global.BulletType.Bullet0XX...   ← 新子弹要在
#                          global.gd 的 BulletType 枚举 + BulletTypeMap 各加一项
#      markers_2d_bullet = [NodePath("../Body/BodyCorrect/Marker2DBullet")]
#    再在 Body/BodyCorrect 下加 Marker2D，位置 = 出手点（花心前方）。
#
# 2. 帧资源加一条 shooting 动画（loop = false），末尾加 method track
#    调 AttackComponent 的 _shoot_bullet()。
#    ⚠️ 投手的攻击是靠 AnimationTree 的 OneShot 触发的，
#       AttackComponentBulletPultBase 里写死了 `../AnimationTree` 和
#       `parameters/OneShot/request`。用 AnimatedSprite2D 就没有 AnimationTree，
#       要么改组件里的触发方式（直接 play(ANIM_ATTACK) + animation_finished 收尾），
#       要么换成 AnimationPlayer + AnimationTree。
#    整帧序列植物推荐前者：手动 play + 信号，和 066 黄桃 / 064 玉露 同一套。
#
# 3. 子弹：extends Bullet000ParabolaBase（抛物线），参考 bullet_012_melon.gd。
#    西瓜的溅射走 SpatterComponent，注意 super() 之后要自己 push_damage_source，
#    否则溅射伤害会记成「其他」。
# ──────────────────────────────────────────────────────────────
