extends Plant000Base
class_name Plant066EMPeach
## 脉冲黄桃（E.M.Peach）：一次性电系植物
##
## 帧资源两条动画：
##   idle   = 待机 30 帧 @15fps，循环（图鉴 / 花园 / 卡面展示）
##   attack = 攻击 27 帧 @15fps，不循环（眼睛渐蓝 + 天线频闪 + 身体胀大）
##
## 攻击动画播完 → 一次电磁脉冲爆炸：
##   范围 5 列 × 5 行（以自身格为中心，上下各 2 行、左右各 2 格）
##   伤害 = 两颗豌豆（40），走普通子弹结算，防具正常掉落
##   表现出 `component_bomb_em_peach.gd`（中心电爆 + 每具僵尸一道电弧）
##
## 爆炸本身不在这里写 —— 走项目通用的死亡链：
##   _finish() → Hp_loss_death() → character_death() → death_language()
##   → bomb_component.judge_death_bomb()

## 动画名（改 frames 资源里的动画名时这里要同步）
const ANIM_IDLE := &"idle"
const ANIM_ATTACK := &"attack"

@onready var anim_sprite: AnimatedSprite2D = $Body/BodyCorrect/ArtRoot/Anim_idle
@onready var bomb_component: BombComponentBase = %BombComponent

## 兜底上限（秒）
## 正常由「动画播完」触发引爆，这里只防动画信号没来（被冻结/暂停卡住），
## 避免植物永远无敌站在场上。一轮 27 帧 / 15fps = 1.8 秒，
## 角色还有 0.9~1.1 倍随机动画速度（最慢约 1.98 秒），所以兜底放 2.6。
@export var attack_delay_max: float = 2.6

## 已经收尾过（动画信号和兜底计时器都可能走到，保证只执行一次）
var _finished := false

## 暂停中种下：攻击挂起，等解除暂停再开打（见 _process）
var _pending_attack := false


func _ready() -> void:
	super()
	## ── 软暂停 ─────────────────────────────────
	## 基类把 Body 设成 PROCESS_MODE_ALWAYS（暂停时植物仍轻摆），而 Anim_idle 是 Body 的子节点，
	## 会跟着一起解冻。黄桃是手动 anim_sprite.play(ANIM_ATTACK) 播攻击的（不走 AnimComponent
	## 那套冻结的状态机），所以暂停中种下时会照样胀大、播完还会 normal 引爆。
	## 这里显式设回 PAUSABLE，让攻击动画跟着游戏一起停；待机时也无所谓，暂停里静止反而更符合直觉。
	if is_instance_valid(anim_sprite):
		anim_sprite.process_mode = Node.PROCESS_MODE_PAUSABLE
	## 平时不需要每帧轮询，只有"暂停中种下"才临时打开。
	## ⚠️ 这里只能跟着 `_pending_attack` 走，不能无条件 `set_process(false)`：
	## `character_000_base._ready()` 里就会调用 `ready_norm()`（早于本行），
	## 暂停中种下时它刚把轮询打开，这里若一把关掉，解除暂停后没人去开打 → 永远停在待机。
	set_process(_pending_attack)


## 普通出战：播攻击动画，播完引爆
func ready_norm():
	super()
	is_show = true
	is_idle = true
	## 存在期间无敌，不被僵尸啃掉（否则会提前收尾，动画播不完整）
	is_ultimate_invincible = true
	if not is_instance_valid(anim_sprite):
		return
	## 暂停中种下：只摆待机，等解除暂停再播攻击。
	## 不加这一层的话，play(ANIM_ATTACK) 会立刻把画面跳到攻击首帧（虽然首帧不胀大，
	## 但那不是待机该有的样子），而且解除暂停前一直停在那一帧。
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
	## （character_000_base.init_random_speed），固定计时对不上
	anim_sprite.animation_finished.connect(_finish, CONNECT_ONE_SHOT)
	_start_fallback_timer()


## 植物本体是 PAUSABLE，暂停期间这里不会被执行 → 解除暂停后的第一帧才真正开打
func _process(_delta: float) -> void:
	if not _pending_attack:
		return
	_start_attack()


## 图鉴 / 关卡前展示：播待机，循环，不消失
func ready_show():
	super()
	if anim_sprite:
		anim_sprite.play(ANIM_IDLE)

## 禅境花园：同样播待机
func ready_garden():
	super()
	if anim_sprite:
		anim_sprite.play(ANIM_IDLE)

## 兜底计时：动画被打断/暂停也会到点收尾
func _start_fallback_timer() -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = attack_delay_max
	timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(timer)
	timer.timeout.connect(_finish)
	timer.start()

## 收尾：解除无敌 → 引爆
## 计时器和动画信号都可能走到这里，用 _finished 保证只执行一次
func _finish() -> void:
	if _finished or is_death or not is_inside_tree():
		return
	_finished = true
	is_ultimate_invincible = false
	## 走死亡链触发亡语引爆：
	## Hp_loss_death() → Hp_loss → curr_hp 归零 → signal_hp_component_death
	## → character_death() → death_language() → bomb_component.judge_death_bomb()
	## 参数用默认 true（保留掉落流程），与琼浆玉露一致
	hp_component.Hp_loss_death()

## 被压扁时不显示压扁贴图，直接消失
func be_flattened():
	if is_ultimate_invincible:
		return
	character_death_disappear()

func be_flattened_from_enemy(_character: Character000Base):
	if is_ultimate_invincible:
		return
	character_death_disappear()

## 亡语：电磁脉冲爆炸（范围/伤害都在 BombComponent 上配）
func death_language():
	if bomb_component:
		bomb_component.judge_death_bomb()
