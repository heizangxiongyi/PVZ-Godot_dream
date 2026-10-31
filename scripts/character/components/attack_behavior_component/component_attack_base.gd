@abstract
extends ComponentNormBase
## 基础攻击组件，攻击组件都有攻击射线检测组件（detect_component）
## 列外:全局攻击组件同时使用全局检测组件
class_name AttackComponentBase

@onready var detect_component: DetectComponent = $DetectComponent

### 是否正在攻击
#var is_attack := false
## 影响是否可以攻击的因素
enum E_IsAttackFactors{
	Enbale,			## 组件是否禁用
	RayEnemy,		## 射线检测到敌人
	Anim,			## 动画是否可以攻击(仙人掌动画切换\气球在空中\扶梯僵尸搭梯子动画)
	Character,		## 特殊角色本身(使用该因素不能有冲突)
}
## 默认攻击射线检测敌人为false
var is_attack_factors:Dictionary[E_IsAttackFactors, bool] = {
	E_IsAttackFactors.RayEnemy:false,
}
## 是否可以攻击的结果
var is_attack_res := false

## 更新是否可以攻击的影响因素,true表示可以攻击
func update_is_attack_factors(value:bool, factor:E_IsAttackFactors):
	is_attack_factors[factor] = value
	is_attack_res = is_attack_factors.values().all(func(v): return v)
	if is_attack_res:
		attack_start()
	else:
		attack_end()

signal signal_change_is_attack(value:bool)

func _ready() -> void:
	super()
	detect_component_init()

func detect_component_init():
	if is_instance_valid(detect_component):
		detect_component.signal_can_attack.connect(update_is_attack_factors.bind(true, E_IsAttackFactors.RayEnemy))
		detect_component.signal_not_can_attack.connect(update_is_attack_factors.bind(false, E_IsAttackFactors.RayEnemy))


## 启用组件
func enable_component(is_enable_factor:E_IsEnableFactor):
	super(is_enable_factor)
	if is_instance_valid(detect_component):
		detect_component.enable_component(is_enable_factor)
	update_is_attack_factors(true, E_IsAttackFactors.Enbale)

## 禁用组件
func disable_component(is_enable_factor:E_IsEnableFactor):
	super(is_enable_factor)
	#print(owner.name)
	if is_instance_valid(detect_component):
		detect_component.disable_component(is_enable_factor)
	update_is_attack_factors(false, E_IsAttackFactors.Enbale)

## 开始攻击
func attack_start():
	#print("开始攻击")
	signal_change_is_attack.emit(true)

## 结束攻击
func attack_end():
	signal_change_is_attack.emit(false)

## 被魅惑
func owner_be_hypno():
	detect_component.owner_be_hypno()

@abstract
func owner_update_speed(speed_product:float)


#region 攻击间隔（对齐原版）
## 原版 PVZ 的攻击间隔规则（PVZ Wiki 精确数据，源自内存逆向）：
##   · 豌豆/蘑菇/仙人掌类：1.36 ~ 1.50 秒（基准 1.50）
##   · 投掷类（卷心菜/玉米/西瓜）：2.86 ~ 3.00 秒（基准 3.00）
##   · 忧郁菇：1.86 ~ 2.00 秒（基准 2.00）
##   · 地刺：1.01 秒（固定）
## 也就是说：**只会比基准值短 0~0.14 秒，永远不会比基准长**，
## 而且这个随机是**每次发射都重抽一次**（内存里那个厘秒计数器归零时重新 rand）。
##
## 本项目原先用的是「种下时抽一次 0.9~1.1 的终身因子」，
## 结果两株植物的节奏会永久错开，越打越不同步；原版因为每发重抽，长期平均一致。
## 所以这里把 InitRandomSpeed 从攻击冷却里剔除，改用下面的原版规则。
const ATTACK_CD_JITTER: float = 0.14
## 冷却下限，防止配置异常时算出 0 或负数把计时器打飞
const ATTACK_CD_MIN: float = 0.05


## 攻击冷却的基准值：各组件都有自己的 attack_cd 字段（默认 1.5）
func get_attack_cd_base() -> float:
	var v: Variant = get("attack_cd")
	if v is float or v is int:
		return float(v)
	return 1.5


## 影响冷却的速度因子乘积，**不含 InitRandomSpeed**
## （那个因子是种下时定死的，喂给冷却会造成永久漂移；冰冻减速等仍照常生效）
func get_attack_cd_speed_product() -> float:
	var product := 1.0
	if owner is Character000Base:
		var factors: Dictionary = owner.influence_speed_factors
		for key in factors:
			if key == Character000Base.E_Influence_Speed_Factor.InitRandomSpeed:
				continue
			product *= float(factors[key])
	## 归零说明被冻住/麻痹，调用方会走暂停分支，这里不参与除法
	if product <= 0.0:
		return 1.0
	return product


## 算出这一轮冷却的 wait_time：基准值减去 0~0.14 秒的随机量，再按其它速度因子缩放
func calc_attack_cd_wait_time() -> float:
	var base := get_attack_cd_base()
	var jitter := randf_range(0.0, minf(ATTACK_CD_JITTER, base * 0.5))
	return maxf(ATTACK_CD_MIN, (base - jitter) / get_attack_cd_speed_product())


## 首次出手前的随机等待（原版：刚种下时计数器是 0~基准值 的随机数）
func get_first_attack_delay() -> float:
	return randf_range(0.0, get_attack_cd_base())
#endregion
