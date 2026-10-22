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

## 普通出战：播攻击动画，播完引爆
func ready_norm():
	super()
	is_show = true
	is_idle = true
	## 存在期间无敌，不被僵尸啃掉（否则会提前收尾，动画播不完整）
	is_ultimate_invincible = true
	if anim_sprite:
		anim_sprite.play(ANIM_ATTACK)
		## 主触发用信号而不是计时器：角色会随机 0.9~1.1 倍动画速度
		## （character_000_base.init_random_speed），固定计时对不上
		anim_sprite.animation_finished.connect(_finish, CONNECT_ONE_SHOT)
	_start_fallback_timer()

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
