extends Bullet000ParabolaBase
class_name Bullet020LotusOrb

## 藕花仙子抛出的水球
##
## 轨迹完全沿用西瓜投手那一套（贝塞尔抛物线 + 逐帧追踪目标修正 + 落地攻击空气），
## 外观借琼浆玉露的水球贴图（55×55），飞行时自转。
## 与西瓜的区别：不溅射、不穿透防具（Norm），命中后额外挂湿身。
##
## 「水球」原本在琼浆玉露那边是 scenes/fx/water_orb.tscn，那个是纯特效节点，
## 自己算 lerp 拱起、没有碰撞也不追踪敌人，所以这里不能直接复用它的轨迹。

## 命中后僵尸湿身持续时间（与琼浆玉露的水球一致）
@export var wet_time: float = 8.0

## 出手停顿：子弹生成后先在出生点停这么久，再开始沿抛物线飞。
## 默认 0 = 生成即起飞。早期为了把「真弹出生点」和「假球最后一帧」对齐，
## 曾设成 1/12（攻击动画一帧），代价是球在嘴边定住 83ms 才窜出去，
## 明显发顿。现在假球帧位已经贴住出生点，不再需要这个停顿。
## 若将来抛物线起点改回头顶、又需要让球在嘴边多留一帧，可以设回 1.0 / 12.0。
@export var launch_delay: float = 0.0

## 停顿剩余时间
var _launch_delay_left := 0.0

## ── 命中音效 ──
## 借琼浆玉露水爆那一发（component_bomb_water 里的 bomb_sfx = &"water_bomb"，
## 资源实际是 zombiesplash.ogg）。音量跟玉露本体保持一致 = +6 dB，不做衰减。
## 西瓜的 melonimpact 已经在场景里关掉（type_bullet_SFX = 0 = Null），不会两声叠着响。
const SFX_ON_HIT: StringName = &"water_bomb"
const SFX_ON_HIT_VOLUME_DB: float = 6.0

## 命中水花相对受击点的横向偏移（px，负 = 左）。
## 基类把特效原点对齐僵尸受击框中心，看着偏右，所以整体往左推这么多。
const FX_OFFSET_X: float = -20.0


func _ready() -> void:
	super()
	## 伤害飘字走水色（#1fd3bf）
	damage_element = Global.E_DamageElement.Water
	_launch_delay_left = launch_delay


func _physics_process(delta: float) -> void:
	## 停顿期间不推进贝塞尔时间，位置就钉在出生点
	if _launch_delay_left > 0.0:
		_launch_delay_left -= delta
		return
	super(delta)


func attack_once(enemy: Character000Base) -> void:
	super(enemy)
	## 水属性额外挂湿身。from_pea 传 false：这不是豌豆类的水
	if is_instance_valid(enemy):
		enemy.be_wet(wet_time)
		## 🔴 命中水花的横向修正必须在 super() 之后再补：
		## bullet_000_base.attack_once() 里有一句
		##   `bullet_effect.global_position.x = enemy.hurt_box_component.global_position.x`
		## 直接把特效原点钉在受击框中心，所以场景里给 BulletEffect 设 position 是被覆盖掉的
		## （试过，改 tscn 里的 position 完全不生效）。只能事后按偏移量纠正。
		if is_instance_valid(bullet_effect):
			bullet_effect.global_position.x += FX_OFFSET_X
		## 只在真砸到僵尸时响。砸空气（落点没目标）走的是 attack_once(null)，
		## 那种情况已经有 splash 水花，不用再叠一声水爆。
		SoundManager.play_character_SFX(SFX_ON_HIT, SFX_ON_HIT_VOLUME_DB)
