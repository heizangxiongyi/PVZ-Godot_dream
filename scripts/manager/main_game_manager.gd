extends Node2D
class_name MainGameManager

#region 游戏测试
@export_group("测试相关")
## 游戏时测试方便修改阳光数
@export var test_change_sun_value := 9999:
	set(value):
		test_change_sun_value = value
		EventBus.push_event("test_change_sun_value", [value])

## 所有僵尸死亡
@export var test_death_all_zombie:=false:
	set(value):
		print("设置值")
		EventBus.push_event("test_death_all_zombie")

## 游戏速度
## INFO: 游戏速度超过8会代码执行顺序会有问题，可能会导致一些莫名其妙的bug
@export var test_time_scale:=1:
	set(value):
		test_time_scale = value
		Engine.time_scale = test_time_scale

#endregion
#region 游戏管理器
@onready var manager: Node = %Manager
@onready var card_manager: CardManager = %CardManager
@onready var hand_manager: HandManager = %HandManager
@onready var zombie_manager: ZombieManager = %ZombieManager
@onready var game_item_manager: GameItemManager = %GameItemManager
@onready var plant_cell_manager: PlantCellManager = %PlantCellManager
@onready var lawn_mover_manager: LawnMoverManager = %LawnMoverManager
@onready var background_manager: BackgroundManager = %BackgroundManager
@onready var day_suns_manager: DaySunsManagner = %DaySunsManager
@onready var zombie_mode_manager: ZombieModeManager = %ZombieModeManager

#endregion

#region UI元素、相机
@onready var camera_2d: MainGameCamera = %Camera2D
@onready var ui_remind_word: UIRemindWord = %UIRemindWord
@onready var level_info: LevelInfo = $CanvasLayerUI/LevelInfo

#endregion

#region 游戏主元素
@onready var canvas_layer_temp: CanvasLayer = %CanvasLayerTemp
@onready var canvas_layer_ui: CanvasLayer = %CanvasLayerUI
@onready var weather_station: Node2D = $CanvasLayerCardSlot/WeatherStation
## 左侧花园道具栏（水壶/肥料/杀虫剂/叶绿素），只有前院/后院那几张关卡场景才有
@onready var garden_tools_ui: CanvasLayer = get_node_or_null(^"GardenToolsUI")
## 右上角菜单按钮（失败时整块战斗 UI 都要收起来，它也算）
@onready var menu_button: Control = get_node_or_null(^"CanvasLayerUI/All_UI/MainGameMenuButton")
## 左下角暂停按钮
@onready var pause_button: TextureButton = get_node_or_null(^"CanvasLayerUI/BtnPreviewBottomLeft/BtnPause")

## 阳光收集位置,出战卡槽时更新
var marker_2d_sun_target: Marker2D
@onready var marker_2d_sun_target_default: Marker2D = %Marker2DSunTargetDefault

## 将子弹\爆炸\阳光
@onready var bullets: Node2D = %Bullets
@onready var bombs: Node2D = %Bombs
@onready var suns: Node2D = %Suns

@onready var coin_bank_label: CoinBankLabel = %CoinBankLabel
## 卡槽
@onready var card_slot_root: CardSlotRoot = %CardSlotRoot
## 僵尸进家panel
@onready var panel_zombie_go_home: Panel = %PanelZombieGoHome
@onready var marker_2d_zombie_go_home: Marker2D = %Marker2DZombieGoHome

## 全局检测组件,用于检测敌人
##TODO:可能会用于检测敌人离开场景后删除
@onready var detect_component_global: DetectComponentGlobal = %DetectComponentGlobal

#endregion

#region 锤子进入节点鼠标显示
## 鼠标是否一致显示,当有锤子时
var is_mouse_visibel_on_hammer:bool = false
@onready var node_mouse_appear_have_hammer:Array[Control] = [
	## 卡槽
	%CardSlotRoot,
	## 菜单
	%MainGameMenuButton, %MainGameMenuOptionDialog, %Dialog
]

#endregion

#region bgm
@export_group("bgm")
## 选卡bgm
var bgm_choose_card: AudioStream = preload("res://assets/audio/BGM/choose_card.mp3")
## 主游戏bgm
var bgm_main_game: AudioStream
#endregion


#region 主游戏运行阶段
enum E_MainGameProgress{
	NONE,			## 无
	CHOOSE_CARD,	## 选卡界面
	PREPARE,		## 准备阶段(红字)
	MAIN_GAME,		## 游戏阶段
	GAME_OVER,		## 游戏结束阶段
	RE_CHOOSE_CARD,	## 多轮游戏重新选卡阶段
}

## 重新选卡是否暂停
var is_pause_on_re_choose_card:=false
var main_game_progress := E_MainGameProgress.NONE:
	set(value):
		main_game_progress = value
		EventBus.push_event("main_game_progress_update", [value])

#endregion

#region 游戏数据
@export_group("地图特殊地形")
## 斜面(屋顶)
@onready var boss_items: Node2D = $BossItems
@export var main_game_slope:MainGameSlope
## 雪人僵尸逃跑概率(默认不使用该概率,赌狗小游戏使用)
var p_yeti_run :float= -1
#endregion

#region 游戏参数
@export_group("本局游戏参数")
## 正常进入游戏会自动更新对应关卡数据,直接进入该场景会使用该关卡数据,并设置is_test=true
@export var game_para : ResourceLevelData
## 若为true,选卡无冷却
var is_test := false
## 当前轮次
var curr_game_round = 1:
	set(value):
		curr_game_round = value
		level_info.set_round(curr_game_round)

## 初始化时是否存档
var is_save_game_data_on_init:=false

#endregion

#endregion
## 调试快捷键：Shift+1 在草坪最后三列各刷满僵尸（5行×3列=15只）
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1 and event.shift_pressed:
			spawn_debug_zombies_last_columns()
		if event.keycode == KEY_2 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z004PoleVaulter)
		if event.keycode == KEY_3 and event.shift_pressed:
			spawn_debug_bucket_column()
		if event.keycode == KEY_4 and event.shift_pressed:
			spawn_debug_football_column()
		if event.keycode == KEY_5 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z013Zamboni)
		if event.keycode == KEY_6 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z018Digger, true)
		if event.keycode == KEY_7 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z021Bungi, true)
		if event.keycode == KEY_8 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z004PoleVaulter)
		if event.keycode == KEY_9 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z017Balloon, true)
		if event.keycode == KEY_0 and event.shift_pressed:
			spawn_debug_zombie_column(Global.ZombieType.Z007ScreenDoor)

		## Ctrl+1 昼夜切换
		if event.keycode == KEY_F1:
			toggle_day_night()
		## F2 多云/阴天循环切换
		if event.keycode == KEY_F2:
			toggle_cloudy_cycle()
		## F3 晴雨切换
		if event.keycode == KEY_F3:
			toggle_rain()
		## F4 雪天切换
		if event.keycode == KEY_F4:
			toggle_snow()
		## F5 冰雹（物理冰雹雨，半接入天气系统）
		if event.keycode == KEY_F5:
			toggle_hail_weather()
		# 闪电独立于降水和滤镜。组合键只触发一次，方便比较两种极性。
		if event.keycode == KEY_F6:
			if event.shift_pressed or event.ctrl_pressed:
				if main_game_progress == E_MainGameProgress.MAIN_GAME and not get_tree().paused:
					_strike_lightning(1 if event.shift_pressed else -1)
			else:
				_lightning_enabled = not _lightning_enabled
				_lightning_left = 0.0

## 方向键风力控制 + 鼠标调试（滚轮缩放、中键拖动）放在 _input（UI之前接收）
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		## Q：切换所有卡牌无冷却。
		## 用 physical_keycode 判断：开了大写、或者换了键盘布局都照样命中。
		var pk: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if pk == KEY_Q:
			toggle_card_no_cooldown()
			return
		if event.keycode == KEY_LEFT:
			toggle_wind_left()
		if event.keycode == KEY_RIGHT:
			toggle_wind_right()
		if event.keycode == KEY_UP:
			_spawn_cloud(3.0)  ## 上键：立马生成3.0倍大云
		if event.keycode == KEY_DOWN:
			_spawn_cloud(2.0)  ## 下键：立马生成2.0倍云
		## Enter：秒杀场上所有僵尸（含僵王）。
		## 放在 _input 而不是 _unhandled_input：_input 先于 GUI 派发，任何有焦点的按钮
		## 也抢不走这个键（选卡"开始"按钮曾经把 Enter 吃掉过）。
		## 只排除选卡阶段（那时场上没僵尸），准备/正式/结算阶段都可用。
		if (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER) \
				and main_game_progress != E_MainGameProgress.NONE \
				and main_game_progress != E_MainGameProgress.CHOOSE_CARD \
				and main_game_progress != E_MainGameProgress.RE_CHOOSE_CARD:
			kill_all_zombies_debug()
			return
	## 鼠标滚轮缩放画布（0.25~2.0倍）
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_2d.zoom = clamp(camera_2d.zoom * 1.15, Vector2(0.25, 0.25), Vector2(2.0, 2.0))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_2d.zoom = clamp(camera_2d.zoom / 1.15, Vector2(0.25, 0.25), Vector2(2.0, 2.0))
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				_is_panning = true
				_pan_start_mouse = event.position
				_pan_start_cam = camera_2d.position
			else:
				_is_panning = false
	## 鼠标中键拖动画布
	if event is InputEventMouseMotion and _is_panning:
		var delta: Vector2 = event.position - _pan_start_mouse
		camera_2d.position = _pan_start_cam - delta / camera_2d.zoom

#region 调试：所有卡牌无冷却（Caps Lock）
## Caps Lock 灯亮 = 所有卡牌无冷却；按回去 = 恢复正常冷却。
## 只放开冷却，阳光照常扣：无冷却不等于白送植物。
var is_card_no_cooldown := false

## 切换"卡片无冷却"
func toggle_card_no_cooldown() -> void:
	is_card_no_cooldown = not is_card_no_cooldown
	## 开和关都把当前正在转的冷却清掉：
	## 否则关掉之后，之前种下的卡还得把旧冷却走完才可用，感觉像没关干净。
	if is_instance_valid(card_manager) and is_instance_valid(card_manager.card_slot_root):
		for card:Card in card_manager.card_slot_root.curr_cards:
			if is_instance_valid(card):
				card.set_card_cool_end()
				card.judge_card_ready()
	print("[调试] 卡片无冷却：", "开" if is_card_no_cooldown else "关")
#endregion

## 昼夜切换（交叉淡入淡出，覆盖层=与当前关卡对立的昼夜背景）
var _is_night: bool = false
var _night_sprite: Sprite2D = null
## 覆盖层是否已激活；基础层昼夜系数（关卡初始状态）
var _overlay_active: bool = false
var _base_factor: float = 1.0
## 昼夜切换防重入锁（10秒渐变期间忽略重复F1，防止多协程并发卡死）
var _is_daynight_toggling: bool = false

## 根据当前关卡背景返回对立昼夜的背景贴图
func _get_opposite_bg_texture() -> Texture2D:
	match game_para.game_BG:
		ResourceLevelData.GameBg.FrontDay:
			return load("res://assets/image/background/background2.jpg")
		ResourceLevelData.GameBg.FrontNight:
			return load("res://assets/image/background/background1.jpg")
		ResourceLevelData.GameBg.Pool:
			## 用带暖黄灯光的自定义副本，原始 background4.jpg 不动
			return load("res://assets/image/background/background4warm.png")
		ResourceLevelData.GameBg.Fog:
			return load("res://assets/image/background/background3.jpg")
		ResourceLevelData.GameBg.Roof:
			## 屋顶黑夜版本（boss战夜景，有月亮星星）
			return load("res://assets/image/background/background6boss.jpg")
	return background_manager.background.texture

func toggle_day_night() -> void:
	## 防重入锁：10秒渐变期间忽略重复F1
	if _is_daynight_toggling:
		return
	_is_daynight_toggling = true
	var bg = background_manager.background
	## 第一次切换时创建覆盖层 Sprite2D，贴图为对立昼夜背景
	if _night_sprite == null:
		_night_sprite = Sprite2D.new()
		_night_sprite.texture = _get_opposite_bg_texture()
		_night_sprite.centered = bg.centered
		_night_sprite.position = bg.position
		_night_sprite.modulate = Color(1, 1, 1, 0)
		bg.add_child(_night_sprite)
		_night_sprite.global_position = bg.global_position
		## 泳池/迷雾关卡：让动态水面节点始终渲染在覆盖背景图之上，防止水面被盖住
		if is_instance_valid(background_manager.pool):
			background_manager.pool.z_index = 1
	var dir_text: String = "黑夜 -> 白天" if _is_night else "白天 -> 黑夜"
	## 目标值：切换到对立昼夜 or 切回原昼夜
	var target_alpha: float = 1.0 if not _overlay_active else 0.0
	var target_factor: float = 1.0 - _base_factor if not _overlay_active else _base_factor
	_show_day_night_countdown(10.0, dir_text)
	## 第一段：0→5秒，渐变到中间值（alpha=0.5, factor=0.5）
	var tween1 = create_tween()
	tween1.tween_property(_night_sprite, "modulate:a", 0.5, 5.0)
	tween1.parallel().tween_method(_set_daynight_factor, _daynight_factor, 0.5, 5.0)
	## 用 timer 等待，不依赖 tween.finished
	await get_tree().create_timer(5.0, false).timeout
	## 如果中途重新开始/退出，节点已销毁，释放锁并返回
	if not is_inside_tree():
		_is_daynight_toggling = false
		return
	## 5秒中间点：切换游戏逻辑（天降阳光、蘑菇睡眠），不碰覆盖层状态
	_is_night = not _is_night
	_update_day_sun_by_weather()
	_refresh_all_mushroom_sleep()
	## 第二段：5→10秒，渐变到目标值
	var tween2 = create_tween()
	tween2.tween_property(_night_sprite, "modulate:a", target_alpha, 5.0)
	tween2.parallel().tween_method(_set_daynight_factor, _daynight_factor, target_factor, 5.0)
	await get_tree().create_timer(5.0, false).timeout
	## 如果中途重新开始/退出，释放锁并返回
	if not is_inside_tree():
		_is_daynight_toggling = false
		return
	## 10秒结束：翻转覆盖层状态，释放锁
	_overlay_active = not _overlay_active
	_is_daynight_toggling = false
## 刷新单个植物的睡眠状态（处理爆炸蘑菇特殊逻辑）
func refresh_plant_sleep(plant: Plant000Base) -> void:
	if not is_instance_valid(plant):
		return
	if plant.plant_type in CardSlotNorm.MUSHROOM_TYPES:
		## 爆炸类蘑菇（寒冰菇、毁灭菇）如果已经醒着，保持醒着
		if plant.plant_type in [Global.PlantType.P015IceShroom, Global.PlantType.P016DoomShroom]:
			if not plant.is_sleeping:
				return
		plant.sleep_component.judge_is_sleeping()

## 刷新场上所有蘑菇的睡眠状态
func _refresh_all_mushroom_sleep() -> void:
	for row in plant_cell_manager.all_plant_cells:
		for cell in row:
			for place in cell.plant_in_cell:
				var plant = cell.plant_in_cell[place]
				if is_instance_valid(plant):
					refresh_plant_sleep(plant)

## ===== 天气系统（昼夜 × 天气强度，天气之间直接过渡不经过原色） =====

## 天气类型
enum WeatherType { NONE, CLOUDY, OVERCAST, RAIN, SNOW, HAIL }

## 昼夜系数：白天=1，黑夜=0（F1控制）
var _daynight_factor: float = 1.0

## 当前天气状态
var _current_weather: WeatherType = WeatherType.NONE
var _is_weather_toggling: bool = false
## 天气颜色（过渡中实时变化）和天气强度（0=无，1=完全有）
var _weather_color: Color = Color(1, 1, 1, 1)
var _weather_strength: float = 0.0
## 当前粒子节点（雨或雪，多云为null）
var _weather_particle_node: GPUParticles2D = null
## 雨量子状态：1=毛毛雨 2=小雨 3=中雨 4=大雨
var _rain_level: int = 2
## 雪量子状态：1=小雪 2=中雪 3=大雪
var _snow_level: int = 2
## 风力系统：方向(-1=左,0=无,1=右) + 等级(0=无,1~12级蒲福风级)
var _wind_direction: int = 0
var _wind_level: int = 0
## 冰雹（F5物理冰雹雨，物理冰雹独立管理，modulate走天气系统）
var _hail_spawn_active: bool = false  ## 是否生成物理冰雹
var _hail_spawn_timer: float = 0.0
var _hail_lane_counter: int = 0  ## 冰雹行分配计数器（轮流分配，确保5行均匀）
## 鼠标高亮圈（天气粒子密集时照亮鼠标周围）
var _mouse_highlight: Node2D = null
## 风力自动旋转（玩游戏模式）：开局自动逆时针旋转，虚线+发射面绕中心转
var _wind_auto_rotate: bool = false
var _wind_auto_angle_deg: float = 0.0
const WIND_AUTO_ROTATE_SPEED_DEG_PER_SEC: float = 30.0  ## 每秒旋转30度（逆时针递减）
## 风力调试标签（左上角黄色文字）
var _wind_debug_label: Label = null
## 鼠标调试：中键拖动画布
var _is_panning: bool = false
var _pan_start_mouse: Vector2 = Vector2.ZERO
var _pan_start_cam: Vector2 = Vector2.ZERO

## 天气资源常量
const RAIN_SCENE = preload("res://scenes/main_game_bg/rain.tscn")
## 雨粒子四级密度（GPUParticles2D.amount_ratio，整体上移后基准）
const RAIN_RATIO_DRIZZLE: float = 0.217  ## 毛毛雨：~1300颗
const RAIN_RATIO_LIGHT: float = 0.324   ## 小雨：~1944颗（原中雨标准）
const RAIN_RATIO_MEDIUM: float = 0.5    ## 中雨：~3000颗（原大雨标准）
const RAIN_RATIO_HEAVY: float = 0.7     ## 大雨：~4200颗（新台阶）
## 雪粒子三级密度（amount=20000基准，无风时小雪300/中雪600/大雪1200；12级风大雪约14400颗）
const SNOW_RATIO_LIGHT: float = 0.015    ## 小雪：300颗
const SNOW_RATIO_MEDIUM: float = 0.03    ## 中雪：600颗
const SNOW_RATIO_HEAVY: float = 0.06     ## 大雪：1200颗
## 天气静态配置表：渐变时间 / 标准颜色 / 有无粒子 — 新增天气只需加一行
const SNOW_TEXTURE = preload("res://assets/image/particles/snow_dot.png")
## 冰雹（F5物理冰雹雨）
const HAIL_STONE_SCENE = preload("res://scenes/bullet/hail_stone.tscn")
const HAIL_SPAWN_INTERVAL: float = 0.05   ## 每0.05秒生成一颗（20颗/秒）
## 三叶草风线特效
const WIND_LINE_TEXTURE = preload("res://assets/image/particles/wind_line.png")
const WIND_LINE_DURATION: float = 1.5  ## 风线持续时间（秒）
const WIND_LINE_MIN_LEVEL: int = 3  ## 风力系统风线的最低显示风级：1~2 级风太弱，不显示风线
const WIND_LINE_MAX_AMOUNT: int = 160  ## 风线粒子池上限（10~12 级用满），实际发射数由 amount_ratio 控制
var _wind_line_particles: GPUParticles2D = null
var _wind_line_timer: float = 0.0
## 风力系统风线（持续显示，方向随风向）
var _wind_system_line_particles: GPUParticles2D = null
## 三叶草风环特效
const WIND_RING_TEXTURE = preload("res://assets/image/particles/wind_ring_v2.png")
var _wind_ring_node: Sprite2D = null
var _wind_ring_timer: float = 0.0
const WIND_RING_ROTATE_SPEED: float = 12.0  ## 旋转速度（弧度/秒，约2圈/秒）
const WIND_RING_TOTAL: float = 2.167  ## 风环总存在时间（0.833秒创建→3.0秒消失）
const WIND_RING_FADE: float = 1.0  ## 最后1秒渐隐（对应三叶草2.0秒死亡后开始淡出）
const WIND_RING_ALPHA: float = 0.8  ## 风环基础透明度
const HAIL_DAMAGE: float = 20.0      ## 每颗伤害20
## 云朵剪影飘过效果
const CLOUD_TEXTURES_75: Array[String] = [
	"res://assets/image/particles/黑云1_75%.png",
	"res://assets/image/particles/黑云2_75%.png",
	"res://assets/image/particles/黑云3_75%.png",
]
const CLOUD_TEXTURES_50: Array[String] = [
	"res://assets/image/particles/黑云1_50%.png",
	"res://assets/image/particles/黑云2_50%.png",
	"res://assets/image/particles/黑云3_50%.png",
]
const CLOUD_SPAWN_INTERVAL_SUNNY: float = 100.0  ## 晴天每100秒生成一朵
const CLOUD_SPAWN_INTERVAL_CLOUDY: float = 40.0  ## 多云每40秒生成一朵
const CLOUD_Y_MIN_DISTANCE: float = 100.0  ## 相邻云朵y位置最小距离
## 云朵速度表：0~5级统一基准值 35，6级跳一档到 50，之后每级 +25
## 6=50 / 7=75 / 8=100 / 9=125 / 10=150 / 11=175 / 12=200（px/秒）
## 速度统一由 _get_cloud_speed() 计算，生成新云和风力变化时更新老云共用同一份表，不要在两处各写一份 match
const CLOUD_SPEED_BASE: float = 35.0
const CLOUD_SPEED_LEVEL6: float = 50.0  ## 6级的起点速度（不是 BASE+STEP，6级只跳 +15）
const CLOUD_SPEED_STEP: float = 25.0
const CLOUD_SPEED_FREE_LEVEL: int = 5  ## 这个等级及以下都用基准速度
var _cloud_spawn_timer: float = 0.0
var _last_cloud_tex_index: int = -1  ## 上次用的贴图索引（-1表示无）
var _last_cloud_y: float = -1.0  ## 上次云朵的y位置（-1表示无）
var _active_clouds: Array[CloudSilhouette] = []  ## 场上所有云朵，用于风力变化时实时更新
const WEATHER_CONFIG = {
	WeatherType.NONE:     {"fade_time": 0.0, "color": Color(1, 1, 1, 1),     "has_particles": false},
	WeatherType.CLOUDY:   {"fade_time": 2.0, "color": Color(0.85, 0.85, 0.9, 1), "has_particles": false},
	WeatherType.OVERCAST: {"fade_time": 2.0, "color": Color(0.7, 0.7, 0.8, 1),  "has_particles": false},
	WeatherType.RAIN:     {"fade_time": 2.0, "color": Color(0.7, 0.7, 0.8, 1),  "has_particles": true},
	WeatherType.SNOW:     {"fade_time": 5.0, "color": Color(0.9, 0.9, 1.15, 1), "has_particles": true},
	WeatherType.HAIL:     {"fade_time": 2.0, "color": Color(0.9, 0.9, 1.15, 1), "has_particles": true},
}
## 12级蒲福风级倾斜角表（从竖直方向偏移，度）— 雨（终端速度6.5m/s）
const WIND_ANGLES_RAIN: Array[float] = [7.9, 20.7, 34.1, 45.9, 55.2, 62.1, 67.2, 71.1, 74.0, 76.2, 78.0, 79.5]
## 12级蒲福风级倾斜角表 — 雪（终端速度1.5m/s）
const WIND_ANGLES_SNOW: Array[float] = [31.0, 58.5, 71.2, 77.4, 80.9, 83.0, 84.5, 85.5, 86.2, 86.8, 87.2, 87.5]
## 12级蒲福风级倾斜角表 — 冰雹（终端速度20m/s，比雨重，倾斜角约为雨的一半）
const WIND_ANGLES_HAIL: Array[float] = [2.6, 7.0, 12.4, 18.5, 25.1, 31.6, 37.8, 43.5, 48.5, 52.9, 56.8, 60.3]
## 12级风级名称
const WIND_LEVEL_NAMES: Array[String] = ["软风", "轻风", "微风", "和风", "清劲风", "强风", "疾风", "大风", "烈风", "狂风", "暴风", "飓风"]
## 旋转发射面方案：虚线固定长度（旋转中心到发射面中心的距离）
const WIND_ROTATE_DISTANCE: float = 300.0
## 发射面半长
const WIND_EMITTER_HALF: float = 1200.0

## 获取天气标准颜色（查表）
## 获取天气标准颜色（查表；雨天根据雨量等级返回对应颜色）
func _get_weather_standard_color(w: WeatherType) -> Color:
	if w == WeatherType.RAIN:
		return _get_rain_color(_rain_level)
	if WEATHER_CONFIG.has(w):
		return WEATHER_CONFIG[w]["color"]
	return Color(1, 1, 1, 1)

## 获取天气淡入淡出时间（查表）
func _get_weather_fade_time(w: WeatherType) -> float:
	if WEATHER_CONFIG.has(w):
		return WEATHER_CONFIG[w]["fade_time"]
	return 0.0

## 天气是否有粒子（查表）
func _weather_has_particles(w: WeatherType) -> bool:
	if WEATHER_CONFIG.has(w):
		return WEATHER_CONFIG[w]["has_particles"]
	return false

## 获取雨量等级对应的天气颜色（毛毛雨=多云色，小雨及以上=雨天色）
func _get_rain_color(level: int) -> Color:
	if level == 1:
		return Color(0.85, 0.85, 0.9, 1)  ## 毛毛雨：和多云一样
	return Color(0.7, 0.7, 0.8, 1)  ## 小雨/中雨/大雨：雨天标准色

## 获取雨量等级对应的粒子密度（amount_ratio）
func _get_rain_amount_ratio(level: int) -> float:
	match level:
		1: return RAIN_RATIO_DRIZZLE
		2: return RAIN_RATIO_LIGHT
		3: return RAIN_RATIO_MEDIUM
		4: return RAIN_RATIO_HEAVY
		_: return RAIN_RATIO_LIGHT

## 将当前雨量等级应用到雨粒子节点
func _apply_rain_level() -> void:
	if is_instance_valid(_weather_particle_node):
		_weather_particle_node.amount_ratio = _get_rain_amount_ratio(_rain_level)

## 将当前雨量等级的速度和大小应用到雨粒子（瞬时，只影响新出生粒子）
## 毛毛雨：最柔；小雨：对齐原版；中雨：粒子大速度快；大雨：最猛
func _apply_rain_velocity_and_scale() -> void:
	if not is_instance_valid(_weather_particle_node):
		return
	var mat = _weather_particle_node.process_material as ParticleProcessMaterial
	if mat == null:
		return
	match _rain_level:
		1:  ## 毛毛雨：速度500~1300，大小1.3，寿命4秒，重力350
			mat.initial_velocity_min = 500.0
			mat.initial_velocity_max = 1300.0
			mat.scale_min = 1.3
			mat.scale_max = 1.3
			mat.gravity = Vector3(0, 350, 0)
			_weather_particle_node.lifetime = 2.0
		2:  ## 小雨：速度500~1300，大小1.5，寿命2秒，重力350
			mat.initial_velocity_min = 500.0
			mat.initial_velocity_max = 1300.0
			mat.scale_min = 1.5
			mat.scale_max = 1.5
			mat.gravity = Vector3(0, 350, 0)
			_weather_particle_node.lifetime = 2.0
		3:  ## 中雨：速度统一500~1300，大小2.0，寿命统一2秒，重力统一350
			mat.initial_velocity_min = 500.0
			mat.initial_velocity_max = 1300.0
			mat.scale_min = 2.0
			mat.scale_max = 2.0
			mat.gravity = Vector3(0, 350, 0)
			_weather_particle_node.lifetime = 2.0
		4:  ## 大雨：速度统一500~1300，大小2.5，寿命统一2秒，重力统一350
			mat.initial_velocity_min = 500.0
			mat.initial_velocity_max = 1300.0
			mat.scale_min = 2.5
			mat.scale_max = 2.5
			mat.gravity = Vector3(0, 350, 0)
			_weather_particle_node.lifetime = 2.0

## 雨量升级（小→中→大），0.5秒渐变，渐变期间锁保护
func _switch_rain_level() -> void:
	if _is_weather_toggling:
		return
	_is_weather_toggling = true
	_rain_level += 1
	## 速度和大小瞬时生效（只影响新出生粒子，旧粒子自然过渡）
	_apply_rain_velocity_and_scale()
	## _apply_rain_velocity_and_scale 会重置 gravity 为纯竖直，需重新应用风力
	_apply_wind_to_particles()
	## 粒子密度和天气颜色用 Tween 同时渐变
	var target_ratio = _get_rain_amount_ratio(_rain_level)
	var target_color = _get_rain_color(_rain_level)
	var tween = create_tween()
	tween.tween_property(_weather_particle_node, "amount_ratio", target_ratio, 0.5)
	tween.parallel().tween_method(_set_weather_color, _weather_color, target_color, 0.5)
	await get_tree().create_timer(0.5, false).timeout
	if not is_inside_tree():
		_is_weather_toggling = false
		return
	_is_weather_toggling = false
	## 雨量变化后更新天降阳光状态（中雨/大雨白天也暂停）
	_update_day_sun_by_weather()

## 根据昼夜和天气更新天降阳光状态
## 规则：夜晚暂停；白天时中雨(3)/大雨(4)暂停，其他天气恢复
func _update_day_sun_by_weather() -> void:
	if _is_night:
		day_suns_manager.pause_day_sun()
		return
	if _current_weather == WeatherType.RAIN and _rain_level >= 3:
		day_suns_manager.pause_day_sun()
	else:
		day_suns_manager.start_day_sun()

## 初始化三叶草风线粒子（GPUParticles2D，最后0.2秒线性渐隐）
func _init_wind_line_particles() -> void:
	_wind_line_particles = GPUParticles2D.new()
	_wind_line_particles.name = "WindLineParticles"
	_wind_line_particles.amount = 80
	_wind_line_particles.lifetime = 1.0
	_wind_line_particles.preprocess = 0.0
	_wind_line_particles.emitting = false
	_wind_line_particles.texture = WIND_LINE_TEXTURE

	var mat = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(783, 300, 0)
	mat.direction = Vector3(1, 0, 0)
	mat.spread = 0.0
	mat.initial_velocity_min = 600.0
	mat.initial_velocity_max = 1200.0
	mat.scale_min = 1.0
	mat.scale_max = 2.0
	mat.color = Color(1, 1, 1, 0.4)
	mat.gravity = Vector3(0, 0, 0)
	## 生命周期透明度渐变：前0.8秒保持40%，最后0.2秒线性降到0
	var color_ramp = Gradient.new()
	color_ramp.add_point(0.0, Color(1, 1, 1, 1))
	color_ramp.add_point(0.8, Color(1, 1, 1, 1))
	color_ramp.add_point(1.0, Color(1, 1, 1, 0))
	mat.color_ramp = color_ramp
	_wind_line_particles.process_material = mat

	add_child(_wind_line_particles)
	_wind_line_particles.position = Vector2(283, 300)
	_wind_line_particles.z_index = 900

	## 风力系统风线（GPUParticles2D，参数同上）
	## ⚠️ amount 固定为粒子池上限，运行时不改它 —— 改 amount 会让 Godot 重建粒子池，
	##    场上所有已发射的线会被瞬间清空（表现为「升档时风线突然全消失再重新冒出」）
	##    实际发射数通过 amount_ratio(0~1) 控制，这个属性只增减激活槽位，不会重置已有粒子
	_wind_system_line_particles = GPUParticles2D.new()
	_wind_system_line_particles.amount = WIND_LINE_MAX_AMOUNT
	_wind_system_line_particles.amount_ratio = 0.5  ## 默认 80 个（对应 7~9 级）
	_wind_system_line_particles.lifetime = 1.0
	_wind_system_line_particles.preprocess = 0.0
	_wind_system_line_particles.emitting = false
	_wind_system_line_particles.texture = WIND_LINE_TEXTURE
	var mat_sys = ParticleProcessMaterial.new()
	mat_sys.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat_sys.emission_box_extents = Vector3(783, 300, 0)
	mat_sys.direction = Vector3(1, 0, 0)
	mat_sys.spread = 0.0
	mat_sys.initial_velocity_min = 600.0
	mat_sys.initial_velocity_max = 1200.0
	mat_sys.scale_min = 1.0
	mat_sys.scale_max = 2.0
	mat_sys.color = Color(1, 1, 1, 0.4)
	mat_sys.gravity = Vector3(0, 0, 0)
	var color_ramp_sys = Gradient.new()
	color_ramp_sys.add_point(0.0, Color(1, 1, 1, 1))
	color_ramp_sys.add_point(0.8, Color(1, 1, 1, 1))
	color_ramp_sys.add_point(1.0, Color(1, 1, 1, 0))
	mat_sys.color_ramp = color_ramp_sys
	_wind_system_line_particles.process_material = mat_sys
	add_child(_wind_system_line_particles)
	_wind_system_line_particles.position = Vector2(283, 300)
	_wind_system_line_particles.z_index = 900

## 三叶草释放技能时触发风线+风环特效
func _on_blover_wind_effect(blover_pos: Vector2 = Vector2.ZERO) -> void:
	if _wind_line_particles != null:
		## 被铲除时风线是整块隐藏的（见 stop_blover_wind_effect），新的一次吹要放回来
		_wind_line_particles.visible = true
		_wind_line_particles.emitting = true
		_wind_line_timer = WIND_LINE_DURATION
	## 创建风环（固定在三叶草格子中心，快速旋转，1.5秒后消失）
	_spawn_wind_ring(blover_pos)

## 在指定位置创建风环特效
func _spawn_wind_ring(pos: Vector2) -> void:
	## 如果已有风环，先移除
	if _wind_ring_node != null and is_instance_valid(_wind_ring_node):
		_wind_ring_node.queue_free()
	_wind_ring_node = Sprite2D.new()
	_wind_ring_node.texture = WIND_RING_TEXTURE
	_wind_ring_node.position = pos + Vector2(10, -40)  ## 上移40，右移10
	_wind_ring_node.scale = Vector2(1.2, 1.2)
	_wind_ring_node.modulate = Color(1, 1, 1, WIND_RING_ALPHA)
	_wind_ring_node.z_index = -1  ## 在三叶草(z_index=0)下方，风环从植物背后透出
	add_child(_wind_ring_node)
	_wind_ring_timer = WIND_RING_TOTAL

## 风环特效每帧更新（旋转+渐隐+倒计时）
func _wind_ring_process(delta: float) -> void:
	if _wind_ring_timer > 0 and _wind_ring_node != null and is_instance_valid(_wind_ring_node):
		_wind_ring_node.rotation += WIND_RING_ROTATE_SPEED * delta
		_wind_ring_timer -= delta
		## 最后1秒渐隐（对应三叶草死亡后开始淡出）
		if _wind_ring_timer < WIND_RING_FADE:
			var alpha: float = WIND_RING_ALPHA * (_wind_ring_timer / WIND_RING_FADE)
			_wind_ring_node.modulate = Color(1, 1, 1, alpha)
		if _wind_ring_timer <= 0:
			_wind_ring_node.queue_free()
			_wind_ring_node = null

## 风线特效每帧更新（倒计时结束后停止发射）
func _wind_line_process(delta: float) -> void:
	if _wind_line_timer > 0:
		_wind_line_timer -= delta
		if _wind_line_timer <= 0 and _wind_line_particles != null:
			_wind_line_particles.emitting = false

## 立刻收掉三叶草的风环/风线（铲除时调用）。
## 🔴 这里**不能**只 `emitting = false`：那只停"产生新粒子"，
## 已经在飞的粒子还会活到 lifetime（1.0s），看起来就是"草铲了风还在刮"。
## 所以风线整块 `visible = false`（下次吹时在 _on_blover_wind_effect 里放回来）。
## 🔴 也不要在三叶草**自然到期**时调这个：自然到期走 _wind_ring_process 的
## 最后 1 秒渐隐（2.0s 植物死 → 3.0s 风环淡完），那是有意的时间线。
## [param blover_pos] 被铲那株三叶草的位置：场上可能有两株，风环只有一个，
## 只有「当前风环就在它头上」才收（否则铲的是还没吹的那株，不能误伤别人的风）。
func stop_blover_wind_effect(blover_pos: Vector2) -> void:
	if _wind_ring_node == null or not is_instance_valid(_wind_ring_node):
		return
	## 风环生成时写的就是 blover_pos + (10, -40)（见 _spawn_wind_ring），位置不会变
	if _wind_ring_node.position.distance_to(blover_pos + Vector2(10, -40)) >= 4.0:
		return
	_wind_ring_node.queue_free()
	_wind_ring_node = null
	_wind_ring_timer = 0.0
	if _wind_line_particles != null:
		_wind_line_particles.emitting = false
		_wind_line_particles.visible = false
	_wind_line_timer = 0.0

## 更新风力系统风线（有风时持续发射，方向随风向；无风时停止）
## ⚠️ 1~2 级风太弱，不显示风线（emitting = false），从 3 级才开始出现
## 密度和速度用两个独立乘数，不再强制同步：
##   密度：3级=基础1/4(20个)，4-6级=基础1/2(40个)，7-9级=基础(80个)，10-12级=基础2倍(160个)
##   速度：3-6级=基础1/2(300~600)，7-9级=基础(600~1200)，10-12级=基础2倍(1200~2400)
## 也就是 3 级「最稀疏但速度已经起来」，和 4-6 级同速、只是线少一半
func _update_wind_system_line() -> void:
	if _wind_system_line_particles == null:
		return
	if _wind_level >= WIND_LINE_MIN_LEVEL and _wind_direction != 0:
		## 只在真正需要时点亮，避免每次调风都重复赋值（重复赋 true 有重启粒子系统的风险）
		if not _wind_system_line_particles.emitting:
			_wind_system_line_particles.emitting = true
		var mat = _wind_system_line_particles.process_material as ParticleProcessMaterial
		if mat != null:
			## 右风从左到右，左风从右到左
			mat.direction = Vector3(_wind_direction, 0, 0)
			## 根据风力等级调整密度和速度（两个乘数分开算）
			var density_mult: float = 1.0
			var speed_mult: float = 1.0
			if _wind_level <= 3:
				density_mult = 0.25
				speed_mult = 0.5
			elif _wind_level <= 6:
				density_mult = 0.5
				speed_mult = 0.5
			elif _wind_level <= 9:
				density_mult = 1.0
				speed_mult = 1.0
			else:
				density_mult = 2.0
				speed_mult = 2.0
			## ⚠️ 用 amount_ratio 而不是 amount：改 amount 会重建粒子池、把场上的线全清空
			##   density_mult 最大是 2.0（10~12级），对应 ratio 1.0，所以乘 0.5
			_wind_system_line_particles.amount_ratio = density_mult * 0.5
			mat.initial_velocity_min = 600.0 * speed_mult
			mat.initial_velocity_max = 1200.0 * speed_mult
	else:
		_wind_system_line_particles.emitting = false

## 获取雪量等级对应的粒子密度（amount_ratio）
func _get_snow_amount_ratio(level: int) -> float:
	match level:
		1: return SNOW_RATIO_LIGHT
		2: return SNOW_RATIO_MEDIUM
		3: return SNOW_RATIO_HEAVY
		_: return SNOW_RATIO_MEDIUM

## 将当前雪量等级的全部属性应用到雪粒子（密度、速度、大小、寿命、重力）
func _apply_snow_properties() -> void:
	if not is_instance_valid(_weather_particle_node):
		return
	var mat = _weather_particle_node.process_material as ParticleProcessMaterial
	if mat == null:
		return
	_weather_particle_node.amount_ratio = _get_snow_amount_ratio(_snow_level)
	match _snow_level:
		1:  ## 小雪：基础速度统一20~60，重力统一40，小、飘、寿命长
			mat.initial_velocity_min = 20.0
			mat.initial_velocity_max = 60.0
			mat.scale_min = 0.15
			mat.scale_max = 1.0
			mat.gravity = Vector3(0, 40, 0)
			_weather_particle_node.lifetime = 12.0
		2:  ## 中雪：基础速度统一20~60，重力统一40
			mat.initial_velocity_min = 20.0
			mat.initial_velocity_max = 60.0
			mat.scale_min = 0.25
			mat.scale_max = 1.4
			mat.gravity = Vector3(0, 40, 0)
			_weather_particle_node.lifetime = 12.0
		3:  ## 大雪：基础速度统一20~60，重力统一40，寿命统一12秒
			mat.initial_velocity_min = 20.0
			mat.initial_velocity_max = 60.0
			mat.scale_min = 0.3
			mat.scale_max = 1.8
			mat.gravity = Vector3(0, 40, 0)
			_weather_particle_node.lifetime = 12.0

## 雪量升级（小→中→大），0.5秒渐变，渐变期间锁保护
func _switch_snow_level() -> void:
	if _is_weather_toggling:
		return
	_is_weather_toggling = true
	_snow_level += 1
	## 速度/大小/寿命/重力瞬时生效（只影响新粒子）
	_apply_snow_properties()
	## _apply_snow_properties 会重置 gravity 为纯竖直，需重新应用风力
	_apply_wind_to_particles()
	## 粒子密度用 Tween 渐变（目标值必须带风力乘数，否则会覆盖_apply_wind_to_particles里设置的正确密度）
	var base_ratio: float = _get_snow_amount_ratio(_snow_level)
	var target_ratio: float = base_ratio
	if _wind_level > 0:
		var density_mult: float = 1.0 + 0.0016 * _wind_level * _wind_level * _wind_level
		target_ratio = clamp(base_ratio * density_mult, 0.0, 1.0)
	var tween = create_tween()
	tween.tween_property(_weather_particle_node, "amount_ratio", target_ratio, 0.5)
	await get_tree().create_timer(0.5, false).timeout
	if not is_inside_tree():
		_is_weather_toggling = false
		return
	_is_weather_toggling = false

## 获取当前风力对应的倾斜角（度，带方向：正=右偏，负=左偏，0=无风）
## 自动旋转模式下直接返回自动角度（任何天气都有倾斜，虚线+发射面绕中心转）
## 手动模式下每次调用都判定当前天气：非雨/雪天返回0；雨/雪天查对应角度表
func _get_wind_angle_deg() -> float:
	if _wind_auto_rotate:
		return _wind_auto_angle_deg
	if _wind_direction == 0 or _wind_level == 0:
		return 0.0
	if _current_weather != WeatherType.RAIN and _current_weather != WeatherType.SNOW and _current_weather != WeatherType.HAIL:
		return 0.0
	var idx: int = _wind_level - 1
	if idx < 0 or idx >= 12:
		return 0.0
	var angle: float
	match _current_weather:
		WeatherType.SNOW:
			angle = WIND_ANGLES_SNOW[idx]
		WeatherType.HAIL:
			angle = WIND_ANGLES_HAIL[idx]
		_:
			angle = WIND_ANGLES_RAIN[idx]
	return _wind_direction * angle

## 获取风力旋转中心（第三行第五列格子中心）
func _get_wind_rotate_center() -> Vector2:
	## 旋转圆心固定为紫色矩形中心(383, 300)，确保发射面与矩形边完美对齐
	return Vector2(383.0, 300.0)

## 计算临界虚线长度（分离轴定理 SAT）：使发射面线段（方向⊥emit_dir，半长动态）刚好不扫过紫色矩形
## 矩形在 emit_dir 方向的最大投影 - 旋转中心在 emit_dir 方向的投影 = 临界长度
func _calc_critical_wind_distance(center: Vector2, emit_dir: Vector2, rect: Rect2 = Rect2(-150, 0, 1066, 600)) -> float:
	## 矩形四个顶点
	var corners = [
		rect.position,
		rect.position + Vector2(rect.size.x, 0.0),
		rect.position + rect.size,
		rect.position + Vector2(0.0, rect.size.y)
	]
	## 四个顶点在 emit_dir 方向的投影，取最大值
	var max_proj: float = -INF
	for c in corners:
		var p: float = emit_dir.x * c.x + emit_dir.y * c.y
		if p > max_proj:
			max_proj = p
	## 旋转中心在 emit_dir 方向的投影
	var center_proj: float = emit_dir.x * center.x + emit_dir.y * center.y
	## 临界长度（再短1像素发射面就会扫进矩形）
	return max(0.0, max_proj - center_proj)

## 获取当前风力下的发射面板信息（中心位置、切线方向、半长），供雨雪粒子和冰雹物理实体共用
func _get_wind_emitter_info() -> Dictionary:
	var angle_deg: float = _get_wind_angle_deg()
	var rad: float = deg_to_rad(angle_deg)
	var center: Vector2 = _get_wind_rotate_center()
	## 虚线方向（从旋转中心指向发射面中心）
	var emit_dir: Vector2 = Vector2(-sin(rad), -cos(rad))
	## 发射面到中心的临界距离
	var ray_dist: float = _calc_critical_wind_distance(center, emit_dir)
	## 雨天和冰雹：发射面距离远150像素
	if _current_weather == WeatherType.RAIN or _current_weather == WeatherType.HAIL:
		ray_dist += 150.0
	## 发射面中心位置
	var emitter_center: Vector2 = center + emit_dir * ray_dist
	## 发射面切线方向（垂直于虚线）
	var tangent: Vector2 = Vector2(cos(rad), -sin(rad))
	## 发射面半长（矩形在面板方向上的投影×倍数÷2）
	## 雨雪用紫色框（宽1066），冰雹用红色框（宽784，正好框住草坪）
	var rect_width: float = 1066.0
	if _current_weather == WeatherType.HAIL:
		rect_width = 784.0
	var proj_len: float = rect_width * abs(cos(rad)) + 600.0 * abs(sin(rad))
	var emitter_mult: float = 2.25
	if _current_weather == WeatherType.HAIL:
		emitter_mult = 1.0  ## 冰雹不用2.25倍，和矩形投影等长
	var emitter_half: float = proj_len * emitter_mult * 0.5
	## 冰雹：发射面板左右各延伸150像素，降低密度
	if _current_weather == WeatherType.HAIL:
		emitter_half += 150.0
	return {"center": emitter_center, "tangent": tangent, "half": emitter_half, "rad": rad}

## 冰雹专用：按行计算发射面板信息（每行独立圆心+统一半径，正确投影后左右错开）
func _get_hail_emitter_info_for_lane(lane: int) -> Dictionary:
	var angle_deg: float = _get_wind_angle_deg()
	var rad: float = deg_to_rad(angle_deg)
	var global_center: Vector2 = _get_wind_rotate_center()
	var emit_dir: Vector2 = Vector2(-sin(rad), -cos(rad))
	var tangent: Vector2 = Vector2(cos(rad), -sin(rad))

	## 该行地面线的左右端点
	var ground_x_start: float = -9.0
	var ground_x_end: float = 775.0
	var lane_ground_y: float = zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
	var y_left: float = lane_ground_y
	var y_right: float = lane_ground_y
	## 屋顶：左边是斜面延伸，y更大（更低）
	if main_game_slope != null and main_game_slope.all_slopes.size() > 0:
		var x_range = main_game_slope.all_slopes[0].slope_global_pos_x_range
		var slope_factor: float = 122.0 / (x_range.y - x_range.x)
		y_left = lane_ground_y + (x_range.y - ground_x_start) * slope_factor
		## 屋顶碰撞面统一下移10像素
		y_left += 10.0
		y_right += 10.0

	var p_left: Vector2 = Vector2(ground_x_start, y_left)
	var p_right: Vector2 = Vector2(ground_x_end, y_right)

	## 该行独立圆心 = 两端点连线的中点
	var lane_center: Vector2 = (p_left + p_right) * 0.5

	## 统一半径 = 下雨天的虚线长度 + 300
	var unified_ray_dist: float = _calc_critical_wind_distance(global_center, emit_dir) + 300.0

	## 发射面板中心 = 该行圆心 + emit_dir×统一半径
	var emitter_center: Vector2 = lane_center + emit_dir * unified_ray_dist

	## 面板半长 = 地面线在tangent方向的投影长度/2 + 150延伸
	var proj_left_tan: float = p_left.x * tangent.x + p_left.y * tangent.y
	var proj_right_tan: float = p_right.x * tangent.x + p_right.y * tangent.y
	var proj_len: float = abs(proj_right_tan - proj_left_tan)
	var emitter_half: float = proj_len * 0.5 + 300.0

	return {"center": emitter_center, "tangent": tangent, "half": emitter_half, "rad": rad, "lane_center": lane_center, "ray_dist": unified_ray_dist}

## 将当前风力应用到天气粒子（旋转发射面方案：虚线绕格子中心旋转，发射面绑在虚线顶端，粒子始终垂直于发射面）
func _apply_wind_to_particles() -> void:
	if not is_instance_valid(_weather_particle_node):
		return
	var mat = _weather_particle_node.process_material as ParticleProcessMaterial
	if mat == null:
		return
	var angle_deg: float = _get_wind_angle_deg()
	var rad: float = deg_to_rad(angle_deg)
	var center: Vector2 = _get_wind_rotate_center()
	## 虚线方向（从旋转中心指向发射面中心）：angle=0时竖直向上，右风时上端向左偏（粒子向右下方飞）
	var emit_dir: Vector2 = Vector2(-sin(rad), -cos(rad))
	## 1. 发射面中心位置 = 旋转中心 + 虚线方向 × SAT临界距离（发射面刚好不扫过紫色矩形，再短1像素就穿进去）
	var ray_dist: float = _calc_critical_wind_distance(center, emit_dir)
	## 雨天特殊：发射面距离比其他天气远150像素
	if _current_weather == WeatherType.RAIN:
		ray_dist += 150.0
	_weather_particle_node.position = center + emit_dir * ray_dist
	## 2. 粒子节点旋转（负角度=逆时针，让本地方向(0,1)旋转后向右倾斜）
	_weather_particle_node.rotation = -rad
	## 3. 发射面长度动态变化：紫色矩形在面板方向上的投影长度×2.25，确保始终覆盖全屏
	var proj_len: float = 1066.0 * abs(cos(rad)) + 600.0 * abs(sin(rad))
	var emitter_half: float = proj_len * 2.25 * 0.5
	mat.emission_box_extents = Vector3(emitter_half, 1.0, 1.0)
	## 4. 粒子本地方向永远垂直向下（节点旋转后世界方向自然倾斜）
	mat.direction = Vector3(0.0, 1.0, 0.0)
	## 5. 贴图旋转：GPUParticles2D 的节点 rotation 不带动粒子贴图，需显式设置 angle 与发射方向一致
	mat.angle_min = angle_deg
	mat.angle_max = angle_deg
	## 5.5 雪天特殊：初速度=基础区间×风力乘数（无风时乘数=1），密度随风力三次方指数补偿
	if _current_weather == WeatherType.SNOW:
		var base_ratio: float = _get_snow_amount_ratio(_snow_level)
		var speed_mult: float = 1.0
		if _wind_level > 0:
			speed_mult = 1.0 + 0.12 * _wind_level * _wind_level
		match _snow_level:
			1, 2, 3:  ## 三种雪基础速度统一为20~60（区别只在密度），再乘风力乘数
				mat.initial_velocity_min = 20.0 * speed_mult
				mat.initial_velocity_max = 60.0 * speed_mult
		if _wind_level > 0:
			var density_mult: float = 1.0 + 0.0016 * _wind_level * _wind_level * _wind_level
			_weather_particle_node.amount_ratio = clamp(base_ratio * density_mult, 0.0, 1.0)
		else:
			_weather_particle_node.amount_ratio = base_ratio
	## 6. 重力：GPUParticles2D 的 gravity 是世界坐标系的（每帧直接累加，不随节点旋转），
	##    需显式设置为与粒子发射方向一致，才能保持恒定倾斜角（直线轨迹）
	var g_mag: float = mat.gravity.length()
	mat.gravity = Vector3(g_mag * sin(rad), g_mag * cos(rad), 0.0)

## 左方向键：左风12级循环（无→1→...→12→无），按反方向则直接切右风1级
## 任何天气下都可设置风力等级；无粒子天气时倾斜角为0，等级保留，切到雨/雪天自动生效
func toggle_wind_left() -> void:
	if _wind_direction == 1:
		_wind_direction = -1
		_wind_level = 1
	else:
		_wind_direction = -1
		_wind_level += 1
		if _wind_level > 12:
			_wind_level = 0
			_wind_direction = 0
	_apply_wind_to_particles()
	_update_all_clouds_wind()
	_update_wind_system_line()

## 右方向键：右风12级循环（无→1→...→12→无），按反方向则直接切左风1级
func toggle_wind_right() -> void:
	if _wind_direction == -1:
		_wind_direction = 1
		_wind_level = 1
	else:
		_wind_direction = 1
		_wind_level += 1
		if _wind_level > 12:
			_wind_level = 0
			_wind_direction = 0
	_apply_wind_to_particles()
	_update_all_clouds_wind()
	_update_wind_system_line()

## 更新风力调试标签文字（左上角黄色）
func _update_wind_debug_label() -> void:
	if _wind_debug_label == null:
		return
	var angle_deg: float = _get_wind_angle_deg()
	if _wind_auto_rotate:
		_wind_debug_label.text = "自动旋转中，倾斜%+.1f度" % angle_deg
		return
	if _wind_direction == 0 or _wind_level == 0:
		_wind_debug_label.text = "无风，倾斜0度"
	else:
		var dir_text: String = "右风" if _wind_direction == 1 else "左风"
		var level_name: String = WIND_LEVEL_NAMES[_wind_level - 1] if _wind_level >= 1 and _wind_level <= 12 else ""
		var extra: String = ""
		if _current_weather == WeatherType.SNOW:
			var speed_mult: float = 1.0 + 0.12 * _wind_level * _wind_level
			var density_mult: float = 1.0 + 0.0016 * _wind_level * _wind_level * _wind_level
			extra = "，雪速度x%.2f，密度x%.2f" % [speed_mult, density_mult]
		_wind_debug_label.text = "%s，%d级风（%s），倾斜%+.1f度%s" % [dir_text, _wind_level, level_name, angle_deg, extra]

## 设置昼夜系数并刷新背景
func _set_daynight_factor(v: float) -> void:
	_daynight_factor = v
	_apply_weather_modulate()

## 设置天气颜色并刷新背景
func _set_weather_color(c: Color) -> void:
	_weather_color = c
	_apply_weather_modulate()

## 设置天气强度并刷新背景
func _set_weather_strength(s: float) -> void:
	_weather_strength = s
	_apply_weather_modulate()

## 应用天气调色：最终强度 = 天气强度 × 昼夜系数
func _apply_weather_modulate() -> void:
	var f = _weather_strength * _daynight_factor
	background_manager.background.modulate = Color(1, 1, 1, 1).lerp(_weather_color, f)

## 供水面节点获取天气变暗颜色（水面自己用贴图交叉处理昼夜，这里乘昼夜系数让黑夜不生效）
func get_water_weather_tint() -> Color:
	var strength = _weather_strength * _daynight_factor
	return Color(1, 1, 1, 1).lerp(_weather_color, strength)

## 创建天气粒子（雨或雪，多云无粒子）
func _create_weather_particles(w: WeatherType) -> void:
	if w == WeatherType.RAIN:
		var full_rain = RAIN_SCENE.instantiate()
		background_manager.frontground.add_child(full_rain)
		var particles: GPUParticles2D = full_rain.get_node("rainParticles")
		full_rain.remove_child(particles)
		particles.position = Vector2(533, 0)
		## 加宽发射口，大风时粒子斜飘也能覆盖全屏
		var rain_mat: ParticleProcessMaterial = particles.process_material
		if rain_mat != null:
			rain_mat.emission_box_extents = Vector3(1200, 1, 1)
		background_manager.frontground.add_child(particles)
		full_rain.queue_free()
		_weather_particle_node = particles
		## 超大可见区域，防止发射面在屏幕外时被视锥剔除导致不发射
		particles.visibility_rect = Rect2(-3000, -3000, 6000, 6000)
		particles.modulate = Color(1, 1, 1, 0)
		_apply_rain_level()
		_apply_rain_velocity_and_scale()
		_apply_wind_to_particles()
	elif w == WeatherType.SNOW:
		var particles = GPUParticles2D.new()
		particles.texture = SNOW_TEXTURE
		particles.amount = 20000
		particles.lifetime = 5.0
		particles.one_shot = false
		particles.emitting = true
		particles.position = Vector2(533, 0)
		var mat = ParticleProcessMaterial.new()
		mat.color = Color(1, 1, 1, 1)
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		mat.emission_box_extents = Vector3(1200, 1, 1)
		mat.direction = Vector3(0, 1, 0)
		mat.spread = 25.0
		mat.initial_velocity_min = 20.0
		mat.initial_velocity_max = 60.0
		mat.gravity = Vector3(0, 40, 0)
		mat.scale_min = 0.3
		mat.scale_max = 1.8
		particles.process_material = mat
		background_manager.frontground.add_child(particles)
		_weather_particle_node = particles
		## 超大可见区域，防止发射面在屏幕外时被视锥剔除导致不发射
		particles.visibility_rect = Rect2(-3000, -3000, 6000, 6000)
		particles.modulate = Color(1, 1, 1, 0)
		_apply_snow_properties()
		_apply_wind_to_particles()
	elif w == WeatherType.HAIL:
		## 冰雹：物理冰雹独立管理，不用GPUParticles2D
		_hail_spawn_active = true
		_hail_spawn_timer = 0.0
		_weather_particle_node = null

## 删除天气粒子
func _destroy_weather_particles() -> void:
	if is_instance_valid(_weather_particle_node):
		_weather_particle_node.queue_free()
	_weather_particle_node = null
	_hail_spawn_active = false  ## 停止生成物理冰雹
	## 注意：此处不重置风力。天气间切换（如雪→雨）需保留风力等级，
	## 由新天气的 _create_weather_particles 末尾 _apply_wind_to_particles 重新查表计算角度。
	## 只有天气彻底结束（变晴天）时，在 _weather_fade_out 里重置风力。

## 天气淡入（从晴天进入某个天气）
func _weather_fade_in(w: WeatherType) -> void:
	var fade_time = _get_weather_fade_time(w)
	var target_color = _get_weather_standard_color(w)
	## 提前更新天气状态，确保 _create_weather_particles 末尾的 _apply_wind_to_particles 能查到正确的风力倾斜角
	_current_weather = w
	_create_weather_particles(w)
	var tween = create_tween()
	if is_instance_valid(_weather_particle_node):
		tween.tween_property(_weather_particle_node, "modulate:a", 1.0, fade_time)
	tween.parallel().tween_method(_set_weather_color, Color(1,1,1,1), target_color, fade_time)
	tween.parallel().tween_method(_set_weather_strength, 0.0, 1.0, fade_time)
	## 用 timer 等待，不依赖 tween.finished，防止 tween 被 kill 后卡死
	await get_tree().create_timer(fade_time, false).timeout

## 天气淡出（从某个天气回到晴天）
func _weather_fade_out(w: WeatherType) -> void:
	var fade_time = _get_weather_fade_time(w)
	var tween = create_tween()
	if is_instance_valid(_weather_particle_node):
		tween.tween_property(_weather_particle_node, "modulate:a", 0.0, fade_time)
	tween.parallel().tween_method(_set_weather_color, _weather_color, Color(1,1,1,1), fade_time)
	tween.parallel().tween_method(_set_weather_strength, _weather_strength, 0.0, fade_time)
	await get_tree().create_timer(fade_time, false).timeout
	_destroy_weather_particles()
	## 天气彻底结束（变晴天）：更新天气状态；风力等级保留，标签由 _process 全局自动刷新
	_current_weather = WeatherType.NONE

## 天气直接过渡（天气A→天气B：modulate连续换色不经过原色，粒子串行切换）
func _weather_transition(from_w: WeatherType, to_w: WeatherType) -> void:
	## 多云↔阴天特殊处理：同属F2控制的阴天程度，均无粒子，只需2秒单段颜色渐变
	if (from_w == WeatherType.CLOUDY or from_w == WeatherType.OVERCAST) and (to_w == WeatherType.CLOUDY or to_w == WeatherType.OVERCAST):
		var c_from = _get_weather_standard_color(from_w)
		var c_to = _get_weather_standard_color(to_w)
		var ct = create_tween()
		ct.tween_method(_set_weather_color, c_from, c_to, 2.0)
		_current_weather = to_w
		await get_tree().create_timer(2.0, false).timeout
		return
	## 无粒子天气→有粒子天气特殊处理：跳过源天气淡出，直接用目标天气淡入时间完成颜色渐变+粒子淡入
	var from_has_particles = _weather_has_particles(from_w)
	var to_has_particles = _weather_has_particles(to_w)
	if not from_has_particles and to_has_particles:
		var in_time2 = _get_weather_fade_time(to_w)
		var cf = _get_weather_standard_color(from_w)
		var ct2 = _get_weather_standard_color(to_w)
		var ct_tween = create_tween()
		ct_tween.tween_method(_set_weather_color, cf, ct2, in_time2)
		_set_weather_strength(1.0)
		_current_weather = to_w
		_create_weather_particles(to_w)
		if is_instance_valid(_weather_particle_node):
			var p_in = create_tween()
			p_in.tween_property(_weather_particle_node, "modulate:a", 1.0, in_time2)
		await get_tree().create_timer(in_time2, false).timeout
		return
	## 有粒子天气→无粒子天气特殊处理：跳过目标淡入，只用源天气淡出时间完成颜色渐变+粒子淡出
	if from_has_particles and not to_has_particles:
		var out_time2 = _get_weather_fade_time(from_w)
		var cf2 = _get_weather_standard_color(from_w)
		var ct3 = _get_weather_standard_color(to_w)
		var ct_tween2 = create_tween()
		ct_tween2.tween_method(_set_weather_color, cf2, ct3, out_time2)
		if is_instance_valid(_weather_particle_node):
			var p_out = create_tween()
			p_out.tween_property(_weather_particle_node, "modulate:a", 0.0, out_time2)
		await get_tree().create_timer(out_time2, false).timeout
		_destroy_weather_particles()
		_current_weather = to_w
		return
	var out_time = _get_weather_fade_time(from_w)
	var in_time = _get_weather_fade_time(to_w)
	var total_time = out_time + in_time
	var from_color = _get_weather_standard_color(from_w)
	var to_color = _get_weather_standard_color(to_w)
	## 启动 modulate 颜色过渡（总时长）
	var color_tween = create_tween()
	color_tween.tween_method(_set_weather_color, from_color, to_color, total_time)
	## 确保天气强度保持1
	_set_weather_strength(1.0)
	## 粒子串行：先旧粒子淡出
	if is_instance_valid(_weather_particle_node):
		var particle_out = create_tween()
		particle_out.tween_property(_weather_particle_node, "modulate:a", 0.0, out_time)
	## 固定等待旧天气淡出时间（无论有没有粒子都等，保证颜色tween节奏）
	await get_tree().create_timer(out_time, false).timeout
	_destroy_weather_particles()
	## 提前更新当前天气，确保 _create_weather_particles 末尾的 _apply_wind_to_particles
	## 能查到新天气的风力角度表（如雪→雨时查雨天表而非雪天表）
	_current_weather = to_w
	## 再创建新粒子并淡入
	_create_weather_particles(to_w)
	if is_instance_valid(_weather_particle_node):
		var particle_in = create_tween()
		particle_in.tween_property(_weather_particle_node, "modulate:a", 1.0, in_time)
	## 等待新天气淡入时间（颜色tween刚好同步完成）
	await get_tree().create_timer(in_time, false).timeout

## 执行天气变化（target 为明确目标，不做“再按一次回晴天”的自动翻转）
func _run_weather_change(target: WeatherType) -> void:
	if _is_weather_toggling:
		return
	_is_weather_toggling = true
	if _current_weather == WeatherType.NONE:
		await _weather_fade_in(target)
	elif target == WeatherType.NONE:
		await _weather_fade_out(_current_weather)
	else:
		await _weather_transition(_current_weather, target)
	_is_weather_toggling = false
	## 天气切换完成后更新天降阳光状态（中雨/大雨白天也暂停）
	_update_day_sun_by_weather()

## F2 多云/阴天循环：晴天/雨/雪→多云，多云→阴天，阴天→晴天
func toggle_cloudy_cycle() -> void:
	var target: WeatherType
	match _current_weather:
		WeatherType.CLOUDY:
			target = WeatherType.OVERCAST
		WeatherType.OVERCAST:
			target = WeatherType.NONE
		_:
			target = WeatherType.CLOUDY
	_run_weather_change(target)

## F3 雨天四级循环：非雨天→毛毛雨→小雨→中雨→大雨→晴天
func toggle_rain() -> void:
	if _is_weather_toggling:
		return
	if _current_weather != WeatherType.RAIN:
		## 进入雨天，默认毛毛雨
		_rain_level = 1
		_run_weather_change(WeatherType.RAIN)
	elif _rain_level < 4:
		## 雨量升级：毛毛雨→小雨→中雨→大雨（0.5秒渐变，锁保护）
		_switch_rain_level()
	else:
		## 大雨→晴天
		_run_weather_change(WeatherType.NONE)

## F4 雪天三级循环：非雪天→小雪→中雪→大雪→晴天
func toggle_snow() -> void:
	if _is_weather_toggling:
		return
	if _current_weather != WeatherType.SNOW:
		## 进入雪天，默认小雪
		_snow_level = 1
		_run_weather_change(WeatherType.SNOW)
	elif _snow_level < 3:
		## 雪量升级：小→中→大（0.5秒渐变，锁保护）
		_switch_snow_level()
	else:
		## 大雪→晴天
		_run_weather_change(WeatherType.NONE)

## F5 冰雹：手动开关（半接入天气系统，modulate统一走天气系统，物理冰雹独立管理）
func toggle_hail_weather() -> void:
	if _current_weather == WeatherType.HAIL:
		_run_weather_change(WeatherType.NONE)
	else:
		_run_weather_change(WeatherType.HAIL)

const StormBolt := preload("res://scripts/fx/storm_bolt.gd")
var _lightning_enabled := false
var _lightning_left := 0.0


func _tick_lightning(delta: float) -> void:
	if not _lightning_enabled or main_game_progress != E_MainGameProgress.MAIN_GAME or get_tree().paused:
		return
	_lightning_left -= delta
	if _lightning_left <= 0.0:
		_strike_lightning()
		_lightning_left = randf_range(3.0, 5.0)


# 与青色辅助线共用同一高度，水面和屋顶按当前行、列计算。
func _ground_line_y(lane: int, x: float) -> float:
	var base_y: float = zombie_manager.all_zombie_rows[lane].zombie_create_position.global_position.y
	if main_game_slope != null and not main_game_slope.all_slopes.is_empty():
		var span := main_game_slope.all_slopes[0].slope_global_pos_x_range
		var gradient := 122.0 / (span.y - span.x)
		var plateau := base_y + 10.0
		if x < span.y:
			return plateau + (span.y - x) * gradient
		if x > 775.0:
			return plateau + (x - 775.0) * tan(atan(gradient) - deg_to_rad(3.0))
		return plateau
	if lane in [2, 3] and game_para.game_BG in [ResourceLevelData.GameBg.Pool, ResourceLevelData.GameBg.Fog]:
		return base_y + 5.0
	return base_y


func _strike_lightning(forced_sign := 0) -> void:
	# Ctrl+F6 仅命中按键时悬停的格子，空格不吸附到邻格植物。
	var hovered: PlantCell
	if forced_sign < 0:
		hovered = hand_manager.curr_plant_cell
		if not is_instance_valid(hovered) or hovered.is_queued_for_deletion():
			return
	var candidates: Array[Plant000Base] = []
	var cells: Array[PlantCell] = []
	for row in plant_cell_manager.all_plant_cells:
		for entry: Variant in row:
			if not is_instance_valid(entry) or not (entry is PlantCell) or entry.is_queued_for_deletion():
				continue
			var cell := entry as PlantCell
			if forced_sign < 0 and cell != hovered:
				continue
			cells.append(cell)
			# 格子可能仍保留已释放的植物。先按槽位读 Variant，避免循环赋值时就触发类型检查。
			for slot in cell.plant_in_cell:
				var occupant: Variant = cell.plant_in_cell.get(slot)
				if not is_instance_valid(occupant) or not (occupant is Plant000Base):
					continue
				var plant := occupant as Plant000Base
				if not plant.is_death and not plant.is_queued_for_deletion() and plant.is_visible_in_tree():
					candidates.append(plant)
	if cells.is_empty():
		return
	var target: Plant000Base
	var point: Vector2
	var impact_cell := hovered
	var polarity := forced_sign
	if forced_sign < 0:
		if not candidates.is_empty():
			target = candidates.front()
	elif forced_sign > 0:
		point = get_global_mouse_position()
		var nearest := INF
		for plant in candidates:
			var distance := (plant.global_position + Vector2.UP * 40.0).distance_squared_to(point)
			if distance < nearest:
				target = plant
				nearest = distance
	else:
		polarity = 1 if randf() < 0.5 else -1
		if candidates.is_empty():
			impact_cell = cells.pick_random()
		else:
			target = candidates.pick_random()
	if target != null and impact_cell == null:
		impact_cell = target.plant_cell
	if not is_instance_valid(impact_cell):
		return
	var lane := impact_cell.row_col.x
	if lane < 0 or lane >= zombie_manager.all_zombie_rows.size():
		return
	point.x = impact_cell.get_global_rect().get_center().x
	point.y = _ground_line_y(lane, point.x) - 10.0
	var bolt := StormBolt.new()
	bullets.add_child(bolt)
	bolt.strike(target, point, polarity)


## 冰雹每帧处理：生成物理冰雹（由天气系统控制 _hail_spawn_active）
func _hail_sky_process(delta: float) -> void:
	if not _hail_spawn_active:
		return
	## 生成冰雹（生成频率随风力等级二次方增长，弥补大风时冰雹飞出屏幕的损失）
	_hail_spawn_timer -= delta
	while _hail_spawn_timer <= 0.0:
		_spawn_hail_bullet()
		_hail_spawn_timer += _get_hail_spawn_interval()

## 计算当前风力等级下的冰雹生成间隔（二次方密度补偿）
## 公式：基础间隔 / (1 + 0.018 × 风级²)
func _get_hail_spawn_interval() -> float:
	var mult: float = 1.0 + 0.018 * float(_wind_level * _wind_level)
	return HAIL_SPAWN_INTERVAL / mult

## 生成一颗冰雹（从发射面板上随机位置下落，轮流分配到5条行，落点x约束在红色框内，砸到地面弹一下）
func _spawn_hail_bullet() -> void:
	var hail: HailStone = HAIL_STONE_SCENE.instantiate()
	## 20%概率生成大冰雹（1.5倍大小，分裂时继承）
	if randf() < 0.2:
		hail.size_multiplier = 1.5
	## 轮流分配目标行（根据当前关卡实际行数，泳池6行/草坪5行），确保每行均匀
	var lane_count: int = zombie_manager.all_zombie_rows.size()
	var rand_lane: int = _hail_lane_counter % lane_count
	_hail_lane_counter += 1
	## 从该行专属的发射面板上随机位置生成（每行独立面板，保证飞行距离相同）
	var info = _get_hail_emitter_info_for_lane(rand_lane)
	var offset: float = randf_range(-info.half, info.half)
	var spawn_pos: Vector2 = info.center + info.tangent * offset
	hail.init_hail(rand_lane, spawn_pos.x)
	hail.global_position = spawn_pos  ## 覆盖初始位置，从发射面板生成
	## 重力方向垂直于发射面板（沿着虚线指向圆心，即向下倾斜）
	var emit_dir: Vector2 = Vector2(-sin(info.rad), -cos(info.rad))
	var launch_dir: Vector2 = -emit_dir
	hail.gravity_dir = launch_dir
	## 初始速度：方向和重力一致，大小 = 3.0 × 风级²（二次方增长）
	var launch_speed: float = 3.0 * float(_wind_level * _wind_level)
	hail.velocity = launch_dir * launch_speed
	## 记录当前风力等级和风向，用于分裂逻辑
	hail.wind_level = _wind_level
	hail.wind_direction = _wind_direction
	hail.damage = HAIL_DAMAGE
	bullets.add_child(hail)

## 云朵剪影飘过效果：晴天每100秒一朵，多云每40秒一朵，阴天及雨雪冰雹无云，9级以上大风无云
## 9级以上只是停止「新生」，已在场的老云仍按 _get_cloud_speed() 继续加速飘走
func _cloud_silhouette_process(delta: float) -> void:
	## 9级及以上大风不生成云朵
	if _wind_level >= 9:
		_cloud_spawn_timer = 0.0
		return

	## 根据天气决定生成间隔
	var interval: float = 0.0
	var texture_list: Array[String] = []
	var target_alpha: float = 1.0
	match _current_weather:
		WeatherType.NONE:
			interval = CLOUD_SPAWN_INTERVAL_SUNNY
			texture_list = CLOUD_TEXTURES_75
			target_alpha = 0.4 / 0.75  ## 贴图75% → 最终40%
		WeatherType.CLOUDY:
			interval = CLOUD_SPAWN_INTERVAL_CLOUDY
			texture_list = CLOUD_TEXTURES_50
			target_alpha = 0.2 / 0.5  ## 贴图50% × modulate(0.2/0.5=0.4) = 最终20%
		_:
			_cloud_spawn_timer = 0.0
			return  ## 阴天/雨/雪/冰雹不生成云朵

	_cloud_spawn_timer += delta
	if _cloud_spawn_timer < interval:
		return
	_cloud_spawn_timer = 0.0

	_spawn_cloud(-1.0, texture_list, target_alpha)

## 生成一朵云。scale_value=-1表示随机大小(1.5~3.0)，否则用指定大小
func _spawn_cloud(scale_value: float = -1.0, texture_list: Array[String] = [], target_alpha: float = 0.5) -> void:
	## 9级及以上大风不生成云朵（手动也不行）
	if _wind_level >= 9:
		return
	## 只有白天才生成云，夜晚或昼夜交替中不生成（已在场上的云自然飘走）
	if _is_night or _is_daynight_toggling:
		return

	## 如果没传贴图列表，根据当前天气自动选
	if texture_list.is_empty():
		match _current_weather:
			WeatherType.NONE:
				texture_list = CLOUD_TEXTURES_75
				target_alpha = 0.4 / 0.75
			WeatherType.CLOUDY:
				texture_list = CLOUD_TEXTURES_50
				target_alpha = 0.3 / 0.5
			_:
				return

	## 随机选一张云朵贴图（排除上次用过的）
	var available_indices: Array[int] = []
	for i in texture_list.size():
		if i != _last_cloud_tex_index:
			available_indices.append(i)
	var tex_index: int = available_indices[randi() % available_indices.size()]
	var tex_path: String = texture_list[tex_index]
	var tex: Texture2D = load(tex_path)
	if tex == null:
		return
	_last_cloud_tex_index = tex_index

	## 黑云1左右翻转
	var is_cloud1: bool = "黑云1" in tex_path

	## 随机选y位置（和上次保持最小距离，最多试10次）
	var pos_y: float = randf_range(100.0, 500.0)
	for _i in range(10):
		if _last_cloud_y < 0.0 or abs(pos_y - _last_cloud_y) >= CLOUD_Y_MIN_DISTANCE:
			break
		pos_y = randf_range(100.0, 500.0)
	_last_cloud_y = pos_y

	## 创建云朵节点
	var cloud = CloudSilhouette.new()
	add_child(cloud)
	## 根据风力等级决定云朵速度（0~5级=35，6级起每级+25）
	var speed: float = _get_cloud_speed()
	## 根据风向决定云朵方向：无风或右风从左向右，左风从右向左
	var cloud_dir: int = 1 if _wind_direction >= 0 else -1
	cloud.setup(tex, pos_y, speed, is_cloud1, cloud_dir)
	if scale_value < 0:
		var s: float = randf_range(2.0, 3.0)
		cloud.scale = Vector2(s, s)
	else:
		cloud.scale = Vector2(scale_value, scale_value)
	cloud.modulate.a = target_alpha
	## 加入活跃云朵列表，销毁时自动移除
	_active_clouds.append(cloud)
	cloud.tree_exited.connect(_on_cloud_exited.bind(cloud))

## 云朵销毁时从列表移除
func _on_cloud_exited(cloud: CloudSilhouette) -> void:
	_active_clouds.erase(cloud)

## 云朵速度：0~5级用基准 35，6级=50，之后每级 +25
## 6=50 / 7=75 / 8=100 / 9=125 / 10=150 / 11=175 / 12=200（px/秒）
## ⚠️ 生成新云(_spawn_cloud)和风力变化时更新老云(_update_all_clouds_wind)都调这里，
##    不要再各写一份 match —— 之前两份只写到 8 级，导致 9 级以上老云速度掉回 35
func _get_cloud_speed() -> float:
	if _wind_level <= CLOUD_SPEED_FREE_LEVEL:
		return CLOUD_SPEED_BASE
	return CLOUD_SPEED_LEVEL6 + CLOUD_SPEED_STEP * float(_wind_level - 6)

## 风力变化时，更新场上所有云朵的方向、速度和翻转
func _update_all_clouds_wind() -> void:
	var speed: float = _get_cloud_speed()
	var cloud_dir: int = 1 if _wind_direction >= 0 else -1
	for cloud in _active_clouds:
		if is_instance_valid(cloud):
			cloud.update_wind(cloud_dir, speed)

## 调试用：昼夜切换倒计时显示
var _countdown_label: Label = null
func _show_day_night_countdown(duration: float, text: String) -> void:
	if _countdown_label != null:
		_countdown_label.queue_free()
	_countdown_label = Label.new()
	_countdown_label.text = text + " 剩余: " + str(snapped(duration, 0.1)) + "s"
	_countdown_label.add_theme_color_override("font_color", Color(0.3, 0.6, 1.0))
	_countdown_label.add_theme_font_size_override("font_size", 32)
	_countdown_label.position = Vector2(get_viewport_rect().size.x / 2 - 150, 100)
	add_child(_countdown_label)
	var elapsed = 0.0
	while elapsed < duration and is_inside_tree() and is_instance_valid(_countdown_label):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if get_tree().paused:
			continue  ## 暂停时冻结倒计时：不累加、不更新显示
		elapsed += get_process_delta_time()
		if is_inside_tree() and is_instance_valid(_countdown_label):
			_countdown_label.text = text + " 剩余: " + str(snapped(duration - elapsed, 0.1)) + "s"
	if _countdown_label != null and is_instance_valid(_countdown_label):
		_countdown_label.queue_free()
		_countdown_label = null


## Enter 调试键：秒杀场上全部僵尸，包括僵王。
## 普通僵尸交给 zombie_manager（它按 all_zombies_1d 清）；
## 僵王是 ZB000Base（不是 Zombie000Base），也不进 all_zombies_1d，只能按类型单独找。
## find_children 的 owned 必须传 false：运行时 instantiate 的节点 owner 为 null，
## 默认 true 会把它过滤掉，结果僵王杀不掉。
func kill_all_zombies_debug() -> void:
	## 先杀普通僵尸、再杀僵王 —— 顺序就决定了「谁最后死」：
	## 普通关卡里若僵王恰好是这一批的最后一只，奖杯就由它发（见 on_boss_trophy_requested）。
	zombie_manager.kill_all_zombies_debug()
	for node: Node in Global.main_game.find_children("*", "", true, false):
		if node is ZB000Base:
			var boss: ZB000Base = node
			if not is_instance_valid(boss) or boss.is_queued_for_deletion():
				continue
			## 不做任何特殊处理：照样发死亡信号、照样请求奖杯，
			## 和正常打死走完全相同的判定，一视同仁。
			boss.character_death_disappear()


func spawn_debug_zombies_last_columns() -> void:
	var rows: int = plant_cell_manager.row_col.x
	var cols: int = plant_cell_manager.row_col.y
	var col_start: int = maxi(0, cols - 6)
	## 调试僵尸站着不动
	## 六列调试状态：火、干、水、黄油、火、冰封；每个格子再叠一只小鬼僵尸
	for row in range(rows):
		var zombie_parent: ZombieRow = zombie_manager.all_zombie_rows[row]
		var create_y: float = zombie_parent.zombie_create_position.global_position.y
		for col in range(col_start, cols):
			var rel_col: int = col - col_start
			## 等僵尸 ready（进入场景树）后再禁用移动，避免 move_component 为空
			var zombie_special := func(zombie: Zombie000Base) -> void:
				zombie.ready.connect(func():
					zombie.move_component.disable_component(ComponentNormBase.E_IsEnableFactor.Character)
					match rel_col:
						0:
							zombie.be_burn(99999.0)
						2:
							zombie.be_wet(99999.0)
						3:
							zombie.be_butter(99999.0)
						4:
							zombie.be_burn(99999.0)
						5:
							zombie.be_ice_freeze(99999.0, 0.0)
				)
			var cell: PlantCell = plant_cell_manager.all_plant_cells[row][col]
			var zombie_init_para: Dictionary = {
				Zombie000Base.E_ZInitAttr.CharacterInitType: Character000Base.E_CharacterInitType.IsNorm,
				Zombie000Base.E_ZInitAttr.Lane: row,
			}
			zombie_manager.create_norm_zombie(
				Global.ZombieType.Z001Norm,
				zombie_parent,
				zombie_init_para,
				Vector2(cell.global_position.x + cell.size.x / 2.0, create_y),
				zombie_special
			)
			## 同站位再刷一只小鬼僵尸，也原地不动、同状态
			zombie_manager.create_norm_zombie(
				Global.ZombieType.Z025Imp,
				zombie_parent,
				zombie_init_para,
				Vector2(cell.global_position.x + cell.size.x / 2.0, create_y),
				zombie_special
			)


func spawn_debug_giants_column() -> void:
	spawn_debug_zombie_column(Global.ZombieType.Z004PoleVaulter)

func spawn_debug_bucket_column() -> void:
	spawn_debug_zombie_column(Global.ZombieType.Z005Bucket)

func spawn_debug_football_column() -> void:
	spawn_debug_zombie_column(Global.ZombieType.Z008Football)

## 在最后列刷一列指定僵尸（5行），正常朝前走
func spawn_debug_zombie_column(zombie_type: Global.ZombieType, is_burn := false) -> void:
	var rows: int = plant_cell_manager.row_col.x
	var cols: int = plant_cell_manager.row_col.y
	var col: int = maxi(0, cols - 1)
	## 调试用：给这列僵尸挂永久灼烧
	var init_zombie_special := Callable()
	if is_burn:
		init_zombie_special = func(zombie: Zombie000Base) -> void:
			zombie.ready.connect(func(): zombie.be_burn(99999.0))
	for row in range(rows):
		var zombie_parent: ZombieRow = zombie_manager.all_zombie_rows[row]
		var create_y: float = zombie_parent.zombie_create_position.global_position.y
		var cell: PlantCell = plant_cell_manager.all_plant_cells[row][col]
		var zombie_init_para: Dictionary = {
			Zombie000Base.E_ZInitAttr.CharacterInitType: Character000Base.E_CharacterInitType.IsNorm,
			Zombie000Base.E_ZInitAttr.Lane: row,
		}
		zombie_manager.create_norm_zombie(
			zombie_type,
			zombie_parent,
			zombie_init_para,
			Vector2(cell.global_position.x + cell.size.x / 2.0, create_y),
			init_zombie_special
		)

func _ready() -> void:
	Global.main_game = self
	## 新的一关，伤害统计从零开始（关卡结束/退出关卡时弹面板用）
	Global.reset_damage_stats()

	## 先获取当前关卡参数
	if Global.game_para != null:
		game_para = Global.game_para
	else:
		is_test = true
	game_para.init_para()
	## 多轮游戏并且有存档
	is_save_game_data_on_init = game_para.game_round != 1 and game_para.save_game_data_main_game != null

	## 订阅总线事件
	event_bus_subscribe()
	## 默认禁用全局敌人检测组件(追踪子弹调用, 放置追踪植物时启用,追踪植物死亡时,检测是否关闭)
	detect_component_global.disable_component(ComponentNormBase.E_IsEnableFactor.Global)
	## 主游戏进程
	main_game_progress = E_MainGameProgress.CHOOSE_CARD
	## 播放选卡bgm
	SoundManager.play_bgm(bgm_choose_card)
	## 连接子节点信号
	signal_connect()
	## 初始化子管理器
	init_manager()
	## 金币label初始化
	Global.coin_value_label = coin_bank_label
	coin_bank_label.visible = false
	## 初始化游戏背景音乐
	_init_game_BGM()
	## 风力调试标签（左上角黄色文字）
	if not OS.has_feature("android"):
		var wind_canvas = CanvasLayer.new()
		wind_canvas.layer = 100
		_wind_debug_label = Label.new()
		_wind_debug_label.text = "无风，倾斜0度"
		_wind_debug_label.position = Vector2(10, 30)
		_wind_debug_label.add_theme_font_size_override("font_size", 22)
		_wind_debug_label.modulate = Color(1, 1, 0, 1)
		wind_canvas.add_child(_wind_debug_label)
		add_child(wind_canvas)

	## 鼠标灯光（雪天/冰雹天气时显示）
	_mouse_highlight = MouseHighlight.new()
	_mouse_highlight.z_index = 500
	add_child(_mouse_highlight)

	## 若有存档
	if is_save_game_data_on_init:
		load_game_main_game()
		start_next_round_game()
	else:
		if game_para.is_zombie_mode:
			zombie_mode_manager.create_all_brain_on_zombie_mode()

		## 如果有戴夫对话
		if game_para.crazy_dave_dialog:
			var crazy_dave:CrazyDave = SceneRegistry.CRAZY_DAVE.instantiate()
			crazy_dave.init_dave(game_para.crazy_dave_dialog)
			canvas_layer_ui.add_child(crazy_dave)
			await crazy_dave.signal_dave_leave_end
			crazy_dave.queue_free()

		## 如果看展示僵尸
		if game_para.look_show_zombie:
			## 创建展示僵尸，等待一秒移动相机
			zombie_manager.create_prepare_show_zombies()
			await get_tree().create_timer(1.0, false).timeout
			await camera_2d.move_look_zombie()
			## 如果可以选卡
			if game_para.can_choosed_card:
				card_manager.card_slot_appear_choose()
			else:
				if not game_para.doctor_battle:
					await get_tree().create_timer(1.0, false).timeout
				no_choosed_card_start_game()
		else:
			main_game_start()

## 主游戏管理器事件总线订阅
func event_bus_subscribe():
	## 手持锤子时，修改鼠标离开ui是否显示鼠标
	EventBus.subscribe("change_is_mouse_visibel_on_hammer", change_is_mouse_visibel_on_hammer)
	## 僵尸进家
	EventBus.subscribe("zombie_go_home", on_zombie_go_home)
	## 创建奖杯
	EventBus.subscribe("create_trophy", create_trophy)
	## 游戏胜利
	EventBus.subscribe("win_main_game", win_main_game)
	## 正常选卡结束后开始游戏
	EventBus.subscribe("card_slot_norm_start_game", choosed_card_start_game)
	## 多轮游戏触发下一轮游戏
	EventBus.subscribe("start_next_round_game", start_next_round_game)
	## 更新阳光收集位置
	EventBus.subscribe("update_marker_2d_sun_target", update_marker_2d_sun_target)
	## 三叶草释放技能时触发风线特效
	EventBus.subscribe("blover_blow_away_in_sky_zombie", _on_blover_wind_effect)


## 更新阳光收集位置
func update_marker_2d_sun_target(new_marker_2d_sun_target:Marker2D):
	marker_2d_sun_target = new_marker_2d_sun_target

#region 游戏关卡初始化
## 初始化管理器
func init_manager():
	## 根据关卡初始昼夜设置昼夜系数（白天=1，黑夜=0），并记录基础状态
	_daynight_factor = 1.0 if game_para.is_day else 0.0
	_base_factor = _daynight_factor
	_is_night = not game_para.is_day
	card_manager.init_card_manager(game_para)
	plant_cell_manager.init_plant_cell_manager(game_para)
	game_item_manager.init_game_item_manager(game_para)
	hand_manager.init_hand_manager(game_para)
	zombie_manager.init_zombie_manager(game_para)
	lawn_mover_manager.init_lawn_mover_manager(game_para)
	background_manager.init_background_manager(game_para)
	_init_wind_line_particles()
	## 初始化时应用一次天气调色（修复启动时背景颜色不对的问题）
	_apply_weather_modulate()
	print("info:管理器初始化完成")

## 子节点之间信号连接
func signal_connect():
	## 植物格子数据与手持管理器信号连接
	plant_cell_manager.signal_connect_plant_cell_with_hand_manager(hand_manager)
	if game_para.is_hammer:
		for ui_node:Control in node_mouse_appear_have_hammer:
			ui_node.mouse_entered.connect(mouse_appear_have_hammer)
			ui_node.mouse_exited.connect(mouse_disappear_have_hammer)

## 初始化游戏bgm
func _init_game_BGM():
	#print(game_para.game_BGM)
	var path_bgm_game = game_para.GameBGMMap[game_para.game_BGM]
	bgm_main_game = load(path_bgm_game) as AudioStream


## 不用选择卡片进行的流程
func no_choosed_card_start_game():
	var preview_hold := 1.0 if game_para.doctor_battle else 2.0
	await get_tree().create_timer(preview_hold, false).timeout
	## 相机移动回游戏场景
	await camera_2d.move_back_ori()
	main_game_start()
#endregion

#region 多轮游戏下一轮
func start_next_round_game():
	## 多轮游戏僵尸管理器计时器触发时，判断是否为最后一轮
	if curr_game_round == game_para.game_round:
		return
	print("-----------------开始下一轮游戏---------------")
	print("下一轮次：", curr_game_round + 1)
	## 先存档
	save_game_main_game()
	## 等待3秒后进行下一轮
	await get_tree().create_timer(3, false).timeout
	## 播放选卡bgm
	if game_para.look_show_zombie:
		## 重新选卡阶段暂停游戏
		start_pause_on_re_choose_card_progress()
		print("----------------播放选卡bgm", bgm_choose_card)
		SoundManager.play_bgm(bgm_choose_card)
	curr_game_round += 1
	main_game_progress = E_MainGameProgress.RE_CHOOSE_CARD
	## 暂停天降阳光（用运行时昼夜状态，F1切换后正确）
	if not _is_night:
		day_suns_manager.pause_day_sun()
	_refresh_all_mushroom_sleep()
	## 更新卡槽数据
	card_manager.start_next_game_card_manager_update()
	## 更新背景,浓雾回退
	background_manager.start_next_game_background_manager_update()
	coin_bank_label.visible = false
	## 更新僵尸管理器
	zombie_manager.start_next_game_zombie_mananger_update()
	## 更新植物格子数据，（创建罐子） 清除植物数据需要等待两帧
	await plant_cell_manager.start_next_game_plant_cell_manager_update()
	zombie_mode_manager.start_next_game_zombie_mode_manager_update()

	## 如果看展示僵尸
	if game_para.look_show_zombie:
		## 创建展示僵尸，等待一秒移动相机
		zombie_manager.create_prepare_show_zombies()
		## 注意：上面 start_pause_on_re_choose_card_progress() 已经进了软暂停，
		## 这两个等待必须 process_always=true，传 false 会让多轮选卡直接卡死
		await get_tree().create_timer(1.0, true).timeout
		await camera_2d.move_look_zombie()
		## 如果可以选卡
		if game_para.can_choosed_card:
			card_manager.card_slot_appear_choose()
		else:
			await get_tree().create_timer(1.0, true).timeout
			no_choosed_card_start_game()
	else:
		main_game_start()


## 下轮选卡时暂停游戏
func start_pause_on_re_choose_card_progress():
	is_pause_on_re_choose_card = true
	## 设置相机可以移动
	camera_2d.process_mode = Node.PROCESS_MODE_ALWAYS
	card_slot_root.process_mode = Node.PROCESS_MODE_ALWAYS
	Global.start_tree_pause(Global.E_PauseFactor.ReChooseCard)

## 下轮选卡结束时取消暂停游戏
func end_pause_on_re_choose_card_progress():
	is_pause_on_re_choose_card = false
	## 设置相机可以移动
	camera_2d.process_mode = Node.PROCESS_MODE_INHERIT
	## CardSlotRoot 场景里就是常驻 ALWAYS（左下角暂停按钮的软暂停期间也要能点卡），
	## 这里恢复成 ALWAYS 而不是 INHERIT，否则会被这次恢复覆盖掉
	card_slot_root.process_mode = Node.PROCESS_MODE_ALWAYS
	Global.end_tree_pause(Global.E_PauseFactor.ReChooseCard)

#endregion

## 选择卡片完成
func choosed_card_start_game():
	## 🔴 防重复触发：选卡的「开始」按钮点完之后并没有被隐藏（只是把整个待选卡槽
	## 平移到屏幕外面），键盘焦点还留在按钮上 —— 于是玩家接着按 Enter（ui_accept）
	## 会反复触发 pressed，每按一次就把这条协程重跑一遍，「好 / 准备 / 开始」三张红字
	## 就跟着一遍遍重播。只有真正处在选卡阶段才允许进入，进入后状态立刻变 PREPARE。
	if main_game_progress != E_MainGameProgress.CHOOSE_CARD \
	and main_game_progress != E_MainGameProgress.RE_CHOOSE_CARD:
		return
	print("选卡完成")
	## 主游戏进程阶段
	main_game_progress = E_MainGameProgress.PREPARE
	## 隐藏待选卡槽
	await card_manager.card_slot_disappear_choose()
	## 相机移动回游戏场景
	await camera_2d.move_back_ori()
	main_game_start()

## 选卡结束，开始游戏
func main_game_start():
	## 已经在游戏阶段就别再来一遍（防重复触发把红字、卡槽刷新、僵尸计时器全带一遍）
	if main_game_progress == E_MainGameProgress.MAIN_GAME:
		return
	if is_pause_on_re_choose_card:
		end_pause_on_re_choose_card_progress()
	print("主游戏开始")
	## 新一轮（多轮游戏不重载场景）重新开放奖杯
	is_trophy_created = false
	## 主游戏进程阶段
	main_game_progress = E_MainGameProgress.PREPARE
	if game_para.is_fog:
		background_manager.fog.come_back_game(5.0)

	## 删除展示僵尸
	if game_para.look_show_zombie:
		zombie_manager.delete_prepare_show_zombies()

	## 开始天降阳光（用运行时昼夜状态，F1切换后正确）
	if not _is_night:
		day_suns_manager.start_day_sun()
	_refresh_all_mushroom_sleep()
	print("生成墓碑", game_para.init_tombstone_num)
	## 生成墓碑
	if game_para.init_tombstone_num > 0:
		plant_cell_manager.create_tombstone(game_para.init_tombstone_num)

	## 等待1秒红字出现
	await get_tree().create_timer(1.0, false).timeout
	await ui_remind_word.ready_set_plant()
	card_manager.card_slot_update_main_game()
	## 显示天气站电子表（屏幕左上角），重置时间并开始走时
	weather_station.start()
	## 主游戏进程阶段
	main_game_progress = E_MainGameProgress.MAIN_GAME

	## 红字结束后一秒修改bgm
	await get_tree().create_timer(1.0, false).timeout
	SoundManager.play_bgm(bgm_main_game)

	zombie_manager.start_game()


#region 游戏结束
## 修改僵尸位置
func change_zombie_position(zombie:Zombie000Base):
	## 要删除碰撞器，不然会闪退(这里好像是因为暂停的时候会重复循环执行一些代码，不清楚为什么)
	zombie.hurt_box_component.free()
	zombie.get_parent().remove_child(zombie)
	panel_zombie_go_home.add_child(zombie)
	zombie.position = marker_2d_zombie_go_home.position
	if game_para.game_BG == ResourceLevelData.GameBg.Roof:
		roof_zombie_go_home(zombie)


func roof_zombie_go_home(zombie:Zombie000Base):
	print("禁用僵尸移动组件")
	zombie.move_component.disable_component(ComponentNormBase.E_IsEnableFactor.GameMode)
	## 注意：这里已经处在 GameOver 软暂停中，计时器必须 process_always=true，
	## 传 false 会永远等不到 timeout，表现就是"僵尸进屋后卡住"
	await get_tree().create_timer(3.0, true).timeout
	var tween = zombie.create_tween()
	tween.tween_property(zombie, "position:y", 300, 10.0).as_relative()



## 僵尸进房
func on_zombie_go_home(zombie:Zombie000Base):
	re_main_game()

	main_game_progress = E_MainGameProgress.GAME_OVER
	card_slot_root.visible = false
	## 失败时把战斗 UI 收干净（对齐原版：卡槽、菜单、暂停、道具栏、天气时钟全消失）
	if is_instance_valid(menu_button):
		menu_button.visible = false
	if is_instance_valid(pause_button):
		pause_button.visible = false
	if is_instance_valid(garden_tools_ui):
		garden_tools_ui.visible = false
	if is_instance_valid(weather_station):
		weather_station.visible = false
	## 关卡 BGM 立刻停掉，之后的失败音乐走 SFX 通道
	SoundManager.stop_bgm()

	## 设置相机可以移动
	camera_2d.process_mode = Node.PROCESS_MODE_ALWAYS
	## 游戏暂停
	Global.start_tree_pause(Global.E_PauseFactor.GameOver)
	call_deferred("change_zombie_position", zombie)
	## 如果有锤子
	if game_item_manager.all_game_items.has(GameItemManager.E_GameItemType.Hammer):
		game_item_manager.all_game_items[GameItemManager.E_GameItemType.Hammer].set_is_used(false)
	## 注意：上面已经 start_tree_pause(GameOver)，这两个等待必须 process_always=true，
	## 否则 await 永远不返回 → 相机不推、失败音效和红字全不出现（"僵尸进屋后卡住"）
	await get_tree().create_timer(1.0, true).timeout

	camera_2d.move_to(Vector2(-200, 0), 2)
	SoundManager.play_other_SFX("losemusic")
	await get_tree().create_timer(3.0, true).timeout
	SoundManager.play_other_SFX("scream")
	ui_remind_word.zombie_won_word_appear()

	## 对齐原版：红字出来停 3 秒，自动弹结算框，不用玩家自己点右上角菜单摸出去
	await get_tree().create_timer(3.0, true).timeout
	## 这 3 秒里节点可能已经没了，别再往下走
	if not is_inside_tree():
		return
	## 只给一个「关闭」：功能就是原来的「返回主菜单」，点了回选关界面
	var choice: StringName = await Global.show_damage_stats_panel()
	if choice == Global.DAMAGE_STATS_OPTION_BUSY or not is_inside_tree():
		return
	if choice == Global.DAMAGE_STATS_OPTION_NO_DATA:
		## 本关零伤害、面板没弹 → 菜单/暂停按钮得放回来，否则玩家没路可走
		if is_instance_valid(menu_button):
			menu_button.visible = true
		if is_instance_valid(pause_button):
			pause_button.visible = true
		return
	Global.end_tree_pause_clear_all_pause_factors()
	Global.time_scale = 1.0
	Engine.time_scale = Global.time_scale
	get_tree().change_scene_to_file(Global.MainScenesMap.get(game_para.game_mode, Global.MainScenesMap[Global.MainScenes.StartMenu]))


#region 奖杯
## 本关/本轮是否已经发过奖杯。
## 僵王的奖杯请求和「最后一只僵尸死光」的判定可能在同一帧各来一次（Enter 清场必然如此），
## 没有这个守卫会抛两个奖杯、把结算跑两遍。
var is_trophy_created := false

## 创建奖杯
func create_trophy(glo_pos:Vector2):
	if is_trophy_created:
		return
	## 如果不是最后一轮游戏，触发下一轮
	if curr_game_round != game_para.game_round:
		start_next_round_game()
		return
	is_trophy_created = true
	print("胜利条件达成，创建奖杯")


	print("=======================游戏结束，您获胜了=======================")
	## 🔴 落点一律按屏幕坐标判界再转回世界：
	##    僵王可能还在入场/离场动画里（按 Enter 秒杀时最常见），trophy_spawn_point 跟着头部
	##    跑到画布外，奖杯就落在屏幕外，玩家看不见也点不到。throw_to() 只修正 x，y 原样照搬。
	##    另外相机可能缩放/平移过，世界坐标和屏幕像素不是 1:1，原来的 750/700 是按 800 宽写死的。
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	var canvas_xform: Transform2D = get_viewport().get_canvas_transform()
	var screen_pos: Vector2 = canvas_xform * glo_pos
	## 原来"太靠边就往中间拉一点"的意图保留，只是改成按实际画布宽度算
	if screen_pos.x > view_size.x * 0.7:
		screen_pos.x = view_size.x * 0.55
	elif screen_pos.x < view_size.x * 0.1:
		screen_pos.x = view_size.x * 0.2
	screen_pos.x = clampf(screen_pos.x, 60.0, view_size.x - 60.0)
	screen_pos.y = clampf(screen_pos.y, 120.0, view_size.y - 120.0)
	glo_pos = canvas_xform.affine_inverse() * screen_pos

	var trophy = SceneRegistry.TROPHY.instantiate()
	Global.main_game.canvas_layer_temp.add_child(trophy)
	trophy.global_position = glo_pos
	throw_to(trophy, trophy.position - Vector2(randf_range(-50,50), 0))

## 手动召唤的僵王请求奖杯（`hm_character._summon_boss()` 连的是这里，不再直连 create_trophy）。
## 博士关：僵王一死就通关，和以前完全一致（关卡自带那只由 zombie_manager 直连 create_trophy，不经过这里）。
## 普通关：手动放的僵王只是「场上多出来的一只」，必须普通僵尸也清空、且已经是最后一波，
##         才算它当最后一只。条件与 _on_zombie_dead 里那条完全一致 ——
##         所以正常打死和 Enter 清场走同一条判定，不做区分。
func on_boss_trophy_requested(glo_pos: Vector2) -> void:
	if game_para.doctor_battle:
		create_trophy(glo_pos)
		return
	if zombie_manager.is_end_wave and zombie_manager.curr_zombie_num == 0:
		create_trophy(glo_pos)

## 奖杯抛出
func throw_to(node:Node2D, target_pos: Vector2, duration: float = 1.0):
	main_game_progress = E_MainGameProgress.GAME_OVER
	var start_pos = node.position
	var peak_pos = start_pos.lerp(target_pos, 0.5)
	peak_pos.y -= 50  # 向上抛

	var tween = create_tween()
	tween.tween_property(node, "position:x", target_pos.x, duration).set_trans(Tween.TRANS_LINEAR)

	tween.parallel().tween_property(node, "position:y", peak_pos.y, duration / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "position:y", target_pos.y, duration / 2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(duration / 2)

#endregion


## 当前关卡完成
func win_main_game():

	## 关卡结束：奖杯发光动画已经演完，这里先弹伤害统计（赢用棕色木框），玩家点「关闭」后再离开
	var choice: StringName = await Global.show_damage_stats_panel([], Global.E_DamagePanelStyle.WOOD)
	if choice == Global.DAMAGE_STATS_OPTION_BUSY:
		return

	## 游戏暂停因素、游戏速度
	Global.end_tree_pause_clear_all_pause_factors()
	Global.time_scale = 1.0
	Engine.time_scale = Global.time_scale

	update_level_state_data_success()
	## 多轮游戏，重置主游戏数据
	if game_para.game_round != 1:
		re_main_game()
	get_tree().change_scene_to_file(Global.MainScenesMap.get(game_para.game_mode, Global.MainScenesMap[Global.MainScenes.StartMenu]))

#endregion


#region 锤子鼠标交互
## 锤子鼠标进入后，显示鼠标
func mouse_appear_have_hammer():
	if main_game_progress == E_MainGameProgress.MAIN_GAME:
		## 如果有锤子
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

## 有锤子时连接该信号
func mouse_disappear_have_hammer():
	## 如果有锤子不显示鼠标（非重新开始、离开游戏）
	if not is_mouse_visibel_on_hammer and main_game_progress == E_MainGameProgress.MAIN_GAME:
		## 如果有锤子
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

## 点击重新开始或主菜单时，修改值，可以一直显示鼠标
func change_is_mouse_visibel_on_hammer(value:bool):
	if game_para.is_hammer:
		is_mouse_visibel_on_hammer = value

#endregion

#region 存档
## 读档系统只能从空白场景读档

## 存档
func save_game_main_game():
	var save_game_data_main_game:ResourceSaveGameMainGame = ResourceSaveGameMainGame.new()
	save_game_data_main_game.curr_game_round = curr_game_round
	## 植物数据
	save_game_data_main_game.plant_cell_manager_data = plant_cell_manager.get_save_game_data_plant_cell_manager()
	## 僵尸, gema_para 自动更新该值
	save_game_data_main_game.curr_max_wave = zombie_manager.zombie_wave_manager.max_wave
	save_game_data_main_game.curr_wave = zombie_manager.zombie_wave_manager.curr_wave
	## 天降阳光
	save_game_data_main_game.day_sun_curr_sun_sum_value = day_suns_manager.curr_sun_sum_value
	## 植物卡槽数据
	save_game_data_main_game.card_manager_data = card_manager.get_save_game_data_card_manager()
	## 小推车数据
	save_game_data_main_game.lawn_mover_manager_data = lawn_mover_manager.get_save_game_data_lawn_mover_manager()

	var path = game_para.get_save_game_path()
	var err = ResourceSaver.save(save_game_data_main_game, path)
	if err != OK:
		push_error("关卡数据存档失败:%s, 错误代码 %d" % [path, err])
	else:
		print("关卡数据存档成功：", path)
		update_level_state_data_multi_round_data(true)


## 重置当前主游戏 多轮关卡存档,多轮关卡数据
func re_main_game():
	## 删除存档(若有存档会删除,没有就跳过)
	game_para.delete_game_data()
	## 更新当前关卡数据
	update_level_state_data_multi_round_data(false)


## 读档
func load_game_main_game():
	if game_para.save_game_data_main_game != null:
		curr_game_round = game_para.save_game_data_main_game.curr_game_round
		var save_game_data_main_game:ResourceSaveGameMainGame = game_para.save_game_data_main_game
		## 罐子模式
		if game_para.is_pot_mode:
			if game_para.is_save_plant_on_pot_mode:
				plant_cell_manager.load_game_data_plant_cell_manager(save_game_data_main_game.plant_cell_manager_data)
		else:
			plant_cell_manager.load_game_data_plant_cell_manager(save_game_data_main_game.plant_cell_manager_data)
		## 天降阳光
		day_suns_manager.curr_sun_sum_value = save_game_data_main_game.day_sun_curr_sun_sum_value
		## 植物卡槽数据
		card_manager.load_game_data_card_manager(save_game_data_main_game.card_manager_data)

#endregion
#region 更新全局关卡数据
## 更新当前关卡数据 (完成)
func update_level_state_data_success():
	## 更新全局关卡数据
	var curr_level_state_data:Dictionary = Global.curr_all_level_state_data.get(game_para.save_game_name, {})
	curr_level_state_data["IsSuccess"] = true
	Global.curr_all_level_state_data[game_para.save_game_name] = curr_level_state_data
	Global.save_global_game_data()

## 更新当前关卡数据 (多轮游戏)
func update_level_state_data_multi_round_data(is_have_multi_round_data:=true):
	## 更新全局关卡数据
	var curr_level_state_data:Dictionary = Global.curr_all_level_state_data.get(game_para.save_game_name, {})
	curr_level_state_data["IsHaveMultiRoundSaveGameData"] = is_have_multi_round_data
	curr_level_state_data["CurrGameRound"] = curr_game_round
	Global.curr_all_level_state_data[game_para.save_game_name] = curr_level_state_data
	Global.save_global_game_data()
#endregion

## 调试：第三行第五列格子中心画蓝色圆 + 发射面 + 垂线
func _draw() -> void:
	if OS.has_feature("android"):
		return
	var center = _get_wind_rotate_center()
	## 1. 格子中心：蓝色实心圆 + 外圈
	draw_circle(center, 15.0, Color(0.2, 0.4, 1.0, 0.85))
	draw_arc(center, 18.0, 0.0, TAU, 32, Color(0.4, 0.7, 1.0, 1.0), 2.0)
	## 2. 发射面板绘制：冰雹天气画5个（每行一个），其他天气画1个
	var emitter_infos: Array = []
	if _current_weather == WeatherType.HAIL:
		var lane_count: int = zombie_manager.all_zombie_rows.size()
		for lane in range(lane_count):
			emitter_infos.append(_get_hail_emitter_info_for_lane(lane))
	else:
		emitter_infos.append(_get_wind_emitter_info())

	for info in emitter_infos:
		var emitter_center: Vector2 = info.center
		var tangent: Vector2 = info.tangent
		var emitter_half: float = info.half
		var rad: float = info.rad
		var emit_dir: Vector2 = Vector2(-sin(rad), -cos(rad))
		## 冰雹用每行自己的圆心，其他天气用全局圆心
		var line_start: Vector2 = center
		var ray_dist: float = emitter_center.distance_to(center)
		if info.has("lane_center"):
			line_start = info.lane_center
			ray_dist = info.ray_dist
		## 3. 圆心到发射面中心的蓝色虚线
		var dash_len = 18.0
		var gap_len = 12.0
		var d = 0.0
		while d < ray_dist:
			var seg_end = min(d + dash_len, ray_dist)
			draw_line(line_start + emit_dir * d, line_start + emit_dir * seg_end, Color(0.1, 0.3, 1.0, 0.7), 4.0)
			d += dash_len + gap_len
		## 每行圆心标记（小蓝点）
		if info.has("lane_center"):
			draw_circle(line_start, 5.0, Color(0.3, 0.5, 1.0, 0.9))
		## 4. 发射面：蓝色加粗实线
		var p1 = emitter_center - tangent * emitter_half
		var p2 = emitter_center + tangent * emitter_half
		draw_line(p1, p2, Color(0.1, 0.3, 1.0, 0.9), 5.0)
		## 发射面中心标记
		draw_circle(emitter_center, 6.0, Color(0.0, 0.9, 1.0, 0.9))
	## 紫色屏幕边框（左边缘 x=-150，宽度1066）
	draw_rect(Rect2(-150, 0, 1066, 600), Color(0.5, 0.0, 0.5, 1.0), false, 4.0)
	## 红色草坪边框（高度600，宽度784，左边缘x=-9）
	draw_rect(Rect2(-9, 0, 784, 600), Color(1.0, 0.0, 0.0, 1.0), false, 4.0)
	## 橙色：所有格子的外接矩形（点击安全区）——暂时不显示
	# var cells_bounds: Rect2 = plant_cell_manager.get_all_cells_global_bounds()
	# if cells_bounds.size != Vector2.ZERO:
	# 	draw_rect(cells_bounds, Color(1.0, 0.6, 0.0, 1.0), false, 3.0)
	## 5. 地面碰撞线（青色）——视觉化斜面：左高右低，左平面→斜面→右平面
	var ground_color = Color(0.0, 1.0, 1.0, 0.9)
	var rows = zombie_manager.all_zombie_rows
	var ground_x_start = -9.0
	var ground_x_end = 775.0
	if main_game_slope != null and main_game_slope.all_slopes.size() > 0:
		var slope = main_game_slope.all_slopes[0]
		var x_range = slope.slope_global_pos_x_range
		var slope_height: float = 122.0  ## 斜面左右高度差（右边比左边高122像素）
		var slope_factor: float = slope_height / (x_range.y - x_range.x)  ## 每向右1像素，y减少多少
		for lane in range(rows.size()):
			var y_right := _ground_line_y(lane, x_range.y)
			## 斜面区（从最左边自然延伸到x_range.y，左低右高）
			var steps = 20
			for i in range(steps):
				var x1 = ground_x_start + (x_range.y - ground_x_start) * float(i) / float(steps)
				var x2 = ground_x_start + (x_range.y - ground_x_start) * float(i + 1) / float(steps)
				var y1 = y_right + (x_range.y - x1) * slope_factor
				var y2 = y_right + (x_range.y - x2) * slope_factor
				draw_line(Vector2(x1, y1), Vector2(x2, y2), ground_color, 2.0)
			## 右边平面区
			draw_line(Vector2(x_range.y, y_right), Vector2(ground_x_end, y_right), ground_color, 2.0)
			## 右下坡（有名无实：参与碰撞和移动，但不参与发射面板投影）
			## 坡度比左斜面小3度，速度不变；用半透明青色虚线区分
			var ds_start_x: float = 775.0
			var ds_length: float = 141.0  ## 终点x=916，与紫色框右边界对齐
			var ds_end_x: float = ds_start_x + ds_length
			var ds_slope: float = tan(atan(slope_factor) - deg_to_rad(3.0))
			var ds_y_end: float = y_right + ds_length * ds_slope
			var ds_color: Color = Color(0.0, 1.0, 1.0, 0.45)
			## 用交替短横线模拟虚线
			var dash_count: int = 12
			for d in range(dash_count):
				if d % 2 == 0:
					var t1: float = float(d) / float(dash_count)
					var t2: float = float(d + 1) / float(dash_count)
					var dx1: float = ds_start_x + (ds_end_x - ds_start_x) * t1
					var dx2: float = ds_start_x + (ds_end_x - ds_start_x) * t2
					var dy1: float = y_right + (ds_y_end - y_right) * t1
					var dy2: float = y_right + (ds_y_end - y_right) * t2
					draw_line(Vector2(dx1, dy1), Vector2(dx2, dy2), ds_color, 3.0)
	else:
		## 草坪/泳池关卡：每行画水平线
		var lawn_dash_end_x: float = 916.0  ## 草坪关卡右边虚线终点（与紫色框右边界对齐）
		var lawn_dash_color: Color = Color(0.0, 1.0, 1.0, 0.45)
		## 判断是否为泳池/迷雾关卡
		var bg = game_para.game_BG
		var is_pool_bg: bool = (bg == ResourceLevelData.GameBg.Pool) or (bg == ResourceLevelData.GameBg.Fog)
		## 泳池/迷雾关卡虚线终点移到x=815
		if is_pool_bg:
			lawn_dash_end_x = 815.0
		for lane in range(rows.size()):
			var gy := _ground_line_y(lane, ground_x_start)
			## 所有行实线都从x=-9开始画
			var line_start_x: float = ground_x_start
			## 实线部分（参与投影映射）
			draw_line(Vector2(line_start_x, gy), Vector2(ground_x_end, gy), ground_color, 2.0)
			## 右边虚线部分（不参与投影，但参与碰撞和滚动）
			var dash_count: int = 10
			for d in range(dash_count):
				if d % 2 == 0:
					var t1: float = float(d) / float(dash_count)
					var t2: float = float(d + 1) / float(dash_count)
					var dx1: float = ground_x_end + (lawn_dash_end_x - ground_x_end) * t1
					var dx2: float = ground_x_end + (lawn_dash_end_x - ground_x_end) * t2
					draw_line(Vector2(dx1, gy), Vector2(dx2, gy), lawn_dash_color, 3.0)

func _process(_delta: float) -> void:
	if not OS.has_feature("android"):
		queue_redraw()
	## 自动旋转模式：每帧更新角度（逆时针递减），并应用到粒子
	if _wind_auto_rotate:
		_wind_auto_angle_deg -= WIND_AUTO_ROTATE_SPEED_DEG_PER_SEC * _delta
		## 角度归一化到 [-360, 360]，防止浮点精度漂移
		if _wind_auto_angle_deg < -360.0:
			_wind_auto_angle_deg += 360.0
		elif _wind_auto_angle_deg > 360.0:
			_wind_auto_angle_deg -= 360.0
		_apply_wind_to_particles()
	## 风力调试标签全局自动刷新（风力等级/方向/天气变化时自动同步，无需各处手动调用）
	_update_wind_debug_label()
	## 冰雹（F5物理冰雹雨）
	_hail_sky_process(_delta)
	_tick_lightning(_delta)
	## 云朵剪影飘过效果
	_cloud_silhouette_process(_delta)
	## 三叶草风线特效倒计时
	_wind_line_process(_delta)
	## 三叶草风环特效（旋转+倒计时）
	_wind_ring_process(_delta)
	## 鼠标灯光：仅雪天/冰雹天气 且 鼠标空载时显示，拿了道具/植物时隐藏
	if _mouse_highlight != null:
		var is_hand_empty: bool = (hand_manager.curr_hm_status == HandManager.E_HandManagerStatus.Null)
		var show_light: bool = is_hand_empty and ((_current_weather == WeatherType.SNOW) or (_current_weather == WeatherType.HAIL))
		_mouse_highlight.visible = show_light
		if show_light:
			_mouse_highlight.global_position = get_global_mouse_position()

## 鼠标灯光：雪天/冰雹天气时在鼠标位置显示黄色径向渐变光（单层渐变，非多层叠加）
class MouseHighlight:
	extends Sprite2D
	func _ready() -> void:
		## 生成径向渐变贴图：圆心80%不透明，边缘0%，线性衰减
		var gradient: Gradient = Gradient.new()
		gradient.set_color(0, Color(1.0, 0.85, 0.4, 0.8))
		gradient.set_color(1, Color(1.0, 0.85, 0.4, 0.0))
		var tex: GradientTexture2D = GradientTexture2D.new()
		tex.gradient = gradient
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)  ## 渐变起点：中心
		tex.fill_to = Vector2(1.0, 0.5)    ## 渐变终点：右边缘
		tex.width = 64
		tex.height = 64
		texture = tex
		## 半径30 = 直径60，贴图64，缩放=60/64
		scale = Vector2(60.0 / 64.0, 60.0 / 64.0)
		set("blend_mode", 1)  ## ADD混合模式，增亮
		z_index = 500
