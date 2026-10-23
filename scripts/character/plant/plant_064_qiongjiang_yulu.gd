extends Plant000Base
class_name Plant064QiongJiangYuLu
## 琼浆玉露：水系一次性植物，攻击动画播完立刻爆炸
## 伤害 / 化灰 / 爆炸特效暂时全部沿用樱桃炸弹
##
## 帧资源里有两条动画：
##   idle   = 待机（44 帧，大轮回：0010→0034→0014→0034→0010），循环，给图鉴/花园展示用
##   attack = 攻击（1230000→1230060 全 31 帧），不循环，播完就炸

## 动画名（改 frames 资源里的动画名时，这里要同步）
const ANIM_IDLE := &"idle"
const ANIM_ATTACK := &"attack"

@onready var bomb_component: BombComponentBase = %BombComponent
@onready var anim_sprite: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle

## 兜底上限（秒）
## 正常由「动画播完」触发爆炸，这里只防动画信号没来（被冻结/被打断/暂停卡住），
## 避免植物永久无敌卡在原地。一轮 31 帧 / 21fps ≈ 1.476 秒，角色还有 0.9~1.1 倍
## 随机动画速度，最慢约 1.64 秒，所以兜底放 2.0。
@export var bomb_delay_max: float = 2.0

## 已经引爆过（防止动画信号和兜底计时器重复触发）
var _detonated := false

## 暂停中种下：攻击挂起，等解除暂停再开打（见 _process）
var _pending_attack := false


func _ready() -> void:
	super()
	## ── 软暂停 ─────────────────────────────────
	## 基类把 Body 设成 PROCESS_MODE_ALWAYS（暂停时植物仍轻摆），Anim_idle 是 Body 的子节点，
	## 会跟着一起解冻。琼浆玉露是手动 anim_sprite.play(ANIM_ATTACK) 播攻击的（不走被冻住的
	## AnimComponent 状态机），所以暂停中种下会照样演完、直接投球引爆，爆炸特效再被冻在原地。
	## 这里显式设回 PAUSABLE，让攻击动画跟着游戏一起停。
	if is_instance_valid(anim_sprite):
		anim_sprite.process_mode = Node.PROCESS_MODE_PAUSABLE
	## 平时不需要每帧轮询，只有"暂停中种下"才临时打开。
	## ⚠️ 这里只能跟着 `_pending_attack` 走，不能无条件 `set_process(false)`：
	## `character_000_base._ready()` 里就会调用 `ready_norm()`（早于本行），
	## 暂停中种下时它刚把轮询打开，这里若一把关掉，解除暂停后没人去开打 → 永远停在待机。
	set_process(_pending_attack)


## 普通出战：播攻击动画，播完立刻炸
func ready_norm():
	super()
	is_show = true
	is_idle = true
	## 存在期间无敌，不被僵尸啃掉（否则会提前引爆）
	is_ultimate_invincible = true
	if not is_instance_valid(anim_sprite):
		return
	## 暂停中种下：只摆待机，等解除暂停再播攻击（否则暂停里就胀大+引爆）
	if get_tree().paused:
		anim_sprite.play(ANIM_IDLE)
		_pending_attack = true
		set_process(true)
		return
	_start_attack()


## 真正开始攻击：播帧 + 接信号 + 起兜底计时
func _start_attack() -> void:
	_pending_attack = false
	set_process(false)
	if not is_instance_valid(anim_sprite):
		return
	anim_sprite.play(ANIM_ATTACK)
	## 主触发用信号而不是计时器：角色会随机 0.9~1.1 倍动画速度
	## （character_000_base.init_random_speed），一轮实际 1.34~1.64 秒，固定计时对不上
	anim_sprite.animation_finished.connect(_detonate, CONNECT_ONE_SHOT)
	_start_fallback_timer()


## 植物本体是 PAUSABLE，暂停期间这里不会被执行 → 解除暂停后的第一帧才真正开打
func _process(_delta: float) -> void:
	if not _pending_attack:
		return
	_start_attack()

## 图鉴 / 关卡前展示：播待机往返动画，循环，不爆炸
func ready_show():
	super()
	if anim_sprite:
		anim_sprite.play(ANIM_IDLE)

## 禅境花园：同样播待机动画
func ready_garden():
	super()
	if anim_sprite:
		anim_sprite.play(ANIM_IDLE)

## 兜底计时：动画被打断/暂停也会到点炸
func _start_fallback_timer() -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = bomb_delay_max
	timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(timer)
	timer.timeout.connect(_detonate)
	timer.start()

## 引爆：自杀 → 触发 character_death → 亡语 → 爆炸
## 计时器和动画信号都可能走到这里，用 _detonated 保证只炸一次
func _detonate() -> void:
	if _detonated or is_death or not is_inside_tree():
		return
	_detonated = true
	is_ultimate_invincible = false
	hp_component.Hp_loss_death()

## 被压扁时不显示压扁贴图，直接死亡爆炸
func be_flattened():
	if is_ultimate_invincible:
		return
	character_death_disappear()

func be_flattened_from_enemy(_character: Character000Base):
	if is_ultimate_invincible:
		return
	character_death_disappear()

## 亡语：爆炸
func death_language():
	bomb_component.judge_death_bomb()
