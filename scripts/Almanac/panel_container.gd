extends Panel
class_name AlmanacCharacterShowPanel
## 图鉴植物信息描述

const CharacterBgMap = {
	"Day": preload("res://assets/image/Almanac/Almanac_GroundDay.jpg"),
	"Ice":preload("res://assets/image/Almanac/Almanac_GroundIce.jpg"),
	"Night": preload("res://assets/image/Almanac/Almanac_GroundNight.jpg"),
	"Pool": preload("res://assets/image/Almanac/Almanac_GroundPool.jpg"),
	"Fog": preload("res://assets/image/Almanac/Almanac_GroundNightPool.jpg"),
	"Roof": preload("res://assets/image/Almanac/Almanac_GroundRoof.jpg")
}

## 背景
@onready var character_bg: TextureRect = $CharacterBg
## 角色名字
@onready var character_name: Label = $AllBg/CharacterName
## 描述
@onready var character_text_1: Label = $AllBg/ScrollContainer/VBoxContainer/CharacterText1
## 参数列表容器
@onready var character_text_2_para: VBoxContainer = $AllBg/ScrollContainer/VBoxContainer/CharacterText2Para
## 提示
@onready var character_text_3_hint: Label = $AllBg/ScrollContainer/VBoxContainer/CharacterText3Hint
## 介绍
@onready var character_text_4_introduction: Label = $AllBg/ScrollContainer/VBoxContainer/CharacterText4Introduction
## 文字滚动容器（僵王的长参数名会撑出横向滚动条，需要单独关掉）
@onready var scroll_container: ScrollContainer = $AllBg/ScrollContainer
##　花费
@onready var cost: HBoxContainer = $AllBg/PlantEndPara/Cost
## 冷却
@onready var cool_time: HBoxContainer = $AllBg/PlantEndPara/CoolTime

## 正在展示的角色
var show_character:Character000Base

## 僵王在详情页（200×200 画面里）的额外放大倍数
## 1.0 = 刚好装进画面；1.2 = 再放大 1.2 倍（四边溢出，被图鉴画面裁掉）
const BOSS_SHOW_SCALE := 1.5
## 僵王在详情页里的额外位移（像素，正数向右/向下；在 fit 居中之后叠加）
const BOSS_SHOW_OFFSET := Vector2(65.0, 45.0)

## 更新图鉴植物信息
func almanac_update_plant_panel(curr_plant_type:Global.PlantType):
	var curr_plant_name = Global.get_plant_info(curr_plant_type, Global.PlantInfoAttribute.PlantName)
	almanac_update_character_panel_common(Global.data_almanac["Plant"][curr_plant_name])

	## 花费
	cost.get_node("Value").text = str(Global.get_plant_info(curr_plant_type,  Global.PlantInfoAttribute.SunCost))
	## 冷却时间
	cool_time.get_node("Value").text = str(Global.get_plant_info(curr_plant_type,  Global.PlantInfoAttribute.CoolTime))
	cool_time.get_node("Value").text += "(秒)"
	## 展示植物
	create_plant(curr_plant_type)

func create_plant(curr_plant_type:Global.PlantType):
	var plant_scene = Global.get_plant_info(curr_plant_type, Global.PlantInfoAttribute.PlantScenes)
	var new_show_plant:Plant000Base = plant_scene.instantiate()
	var plant_init_para:Dictionary = {Plant000Base.E_PInitAttr.CharacterInitType:Character000Base.E_CharacterInitType.IsShow}
	new_show_plant.init_plant(plant_init_para)
	character_bg.add_child(new_show_plant)
	new_show_plant.position = Vector2(100,120)

	special_plant_update_pos(new_show_plant)

	if is_instance_valid(show_character):
		show_character.queue_free()

	show_character = new_show_plant

## 生成的特殊植物修改位置
func special_plant_update_pos(new_show_plant:Plant000Base):
	match new_show_plant.plant_type:
		Global.PlantType.P048CobCannon:
			new_show_plant.position = Vector2(60,130)


## 更新图鉴僵尸信息
func almanac_update_zombie_panel(curr_zombie_type:Global.ZombieType):
	var curr_zombie_name = Global.get_zombie_info(curr_zombie_type, Global.ZombieInfoAttribute.ZombieName)
	almanac_update_character_panel_common(Global.data_almanac["Zombie"][curr_zombie_name])
	create_zombie(curr_zombie_type)

func create_zombie(curr_zombie_type:Global.ZombieType):
	## 每次切换先恢复默认滚动行为，僵王分支再单独关掉
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	## 僵王走 SceneRegistry 里开机就 preload 好的常驻场景（图鉴打开、点卡片全程零加载），
	## 其余僵尸走 Global 表（它们的场景本来就被表持有，load 是缓存命中）
	var zombie_scene: PackedScene = SceneRegistry.ZOMBIE_BOSS_SCENE if curr_zombie_type == Global.ZombieType.Z026Boss else Global.get_zombie_scene(curr_zombie_type)
	var new_show_zombie:Character000Base = zombie_scene.instantiate()
	if curr_zombie_type == Global.ZombieType.Z026Boss:
		## 🔴 僵王（ZB000Base）没有 init_zombie：靠 character_init_type 在 _ready 里分派，
		##    必须在 add_child 之前设成 IsShow，才会走 ready_show()（只播待机、不启动战斗状态机）。
		new_show_zombie.character_init_type = Character000Base.E_CharacterInitType.IsShow
	else:
		var zombie_init_para:Dictionary = {Zombie000Base.E_ZInitAttr.CharacterInitType:Character000Base.E_CharacterInitType.IsShow}
		new_show_zombie.init_zombie(zombie_init_para)
	character_bg.add_child(new_show_zombie)
	new_show_zombie.position = Vector2(100,166)
	special_zombie_update_pos(curr_zombie_type, new_show_zombie)
	if is_instance_valid(show_character):
		show_character.queue_free()
	show_character = new_show_zombie

## 生成的特殊僵尸修改位置
## 🔴 不能读 new_show_zombie.zombie_type：僵王是 ZB000Base，没有这个属性（只有 Zombie000Base 有），
##    所以僵尸类型由调用方传进来。
func special_zombie_update_pos(curr_zombie_type:Global.ZombieType, new_show_zombie:Character000Base):
	match curr_zombie_type:
		Global.ZombieType.Z024Gargantuar:
			new_show_zombie.position = Vector2(100,200)
		Global.ZombieType.Z026Boss:
			## 僵王的参数名「韧性(受僵尸机器人保护)」比 255px 的文本栏宽，会撑出一条横向滚动条。
			## 这里直接关掉横向滚动（滚动条随之消失），代价是那行末端会被裁几个像素。
			scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			## 僵王机甲比普通僵尸大一个数量级，场景还自带全屏背景：先关背景，
			## 再按可见 Sprite 的包围盒缩进 CharacterBg（200×200）居中。
			## BOSS_SHOW_SCALE 是「刚好装满 200×200」之后的额外倍数，放大后超出的边由图鉴画面裁掉。
			AlmanacZombieCard.hide_boss_background(new_show_zombie)
			AlmanacZombieCard.fit_character_in_area(
				new_show_zombie, Vector2(200, 200), Vector2(100, 100), 10.0, BOSS_SHOW_SCALE)
			## fit 是绝对定位（按包围盒居中），所以偏移要叠在它后面
			new_show_zombie.position += BOSS_SHOW_OFFSET

## 更新通用数据
func almanac_update_character_panel_common(data_almanac_character:Dictionary):
	character_bg.texture = CharacterBgMap[data_almanac_character["背景"]]
	## 名字
	character_name.text = data_almanac_character["名字"]
	## 描述
	character_text_1.text = data_almanac_character["描述"]
	var num_para = data_almanac_character["参数"].size()
	## 参数
	for i in range(num_para):
		var curr_plant_para = character_text_2_para.get_child(i)
		var curr_key = data_almanac_character["参数"].keys()[i]
		var key_label: Label = curr_plant_para.get_node("Key")
		key_label.text = curr_key
		key_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if curr_key == "选敌" else Control.SIZE_SHRINK_CENTER
		curr_plant_para.get_node("Value").text = data_almanac_character["参数"][curr_key]
		curr_plant_para.visible = true
	for i in range(num_para, character_text_2_para.get_children().size()):
		character_text_2_para.get_child(i).visible = false
	## 提示
	if data_almanac_character.has("提示"):
		character_text_3_hint.text = data_almanac_character["提示"]
		character_text_3_hint.visible = true
	else:
		character_text_3_hint.visible = false
	## 简介
	character_text_4_introduction.text = data_almanac_character["简介"]


#endregion
