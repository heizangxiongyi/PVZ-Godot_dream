extends Node
## 散落的加载场景


## 花园植物格子
var PLANT_CELL_GARDEN:PackedScene= load("res://scenes/garden/plant_cell_garden.tscn")
## 花园需求气泡
var GARDEN_SPEECH_BUBBLE = load("res://scenes/garden/garden_speech_bubble.tscn")
## 花园花盆
const GARDEN_FLOWER_POT = preload("res://scenes/garden/garden_flower_pot.tscn")


## 戴夫
var CRAZY_DAVE:PackedScene = load("res://scenes/crazy_dave/crazy_dave.tscn")

## 提示信息
const REMINDER_INFORMATION:PackedScene = preload("res://scenes/ui/reminder_information.tscn")

## 钻石、金币、银币、
const COIN_DIAMOND:PackedScene = preload("res://scenes/item/game_scenes_item/drop/coin_diamond.tscn")
const COIN_GOLD:PackedScene = preload("res://scenes/item/game_scenes_item/drop/coin_gold.tscn")
const COIN_SILVER:PackedScene = preload("res://scenes/item/game_scenes_item/drop/coin_silver.tscn")
const PRESENT:PackedScene = preload("res://scenes/item/game_scenes_item/drop/present.tscn")

## 待选卡槽
var CARD_CANDIDATE_CONTAINER = load("res://scenes/ui/all_cards/card_candidate_container.tscn")
## 植物种植特效
const PLANT_START_EFFECT = preload("res://scenes/item/game_scenes_item/plant_effect/plant_start_effect.tscn")
const PLANT_START_EFFECT_WATER = preload("res://scenes/item/game_scenes_item/plant_effect/plant_start_effect_water.tscn")

## 坑洞
const DOOM_SHROOM_CRATER = preload("res://scenes/fx/doom_shroom_crater.tscn")

## 墓碑
var TOMBSTONE = load("res://scenes/item/game_scenes_item/tombstone.tscn")


## 舞王管理器
var JACKSON_MANAGER = load("res://scenes/character/components/jackson_manager.tscn")

## 奖杯
var TROPHY = load("res://scenes/item/game_scenes_item/trophy.tscn")

## 冰冻僵尸特效
const ICE_EFFECT = preload("res://scenes/fx/ice_effect.tscn")
## 水豌豆湿身滴水特效
const WATER_EFFECT = preload("res://scenes/fx/water_effect.tscn")
## 火焰灼烧小火苗特效
const BURN_EFFECT = preload("res://scenes/fx/burn_effect.tscn")
## 泳池水花场景
const SPLASH = preload("res://scenes/item/game_scenes_item/splash.tscn")
## 火焰特效(火爆辣椒\火焰豌豆)
var FIRE = load("res://scenes/fx/fire.tscn")
## 黄油特效
const BUTTER_SPLAT = preload("res://scenes/fx/butter_splat.tscn")
## 藕花仙子大招：佛光水球命中后僵尸脚下的水漩涡（目前只有美术表现）
const LOTUS_VORTEX = preload("res://scenes/fx/lotus_vortex.tscn")

## 阳光
var SUN = load("res://scenes/item/game_scenes_item/sun.tscn")

## 泥土上升特效
const DIRT_RISE_EFFECT = preload("res://scenes/character/item/dirt_rise_effect.tscn")

## 梯子
const LADDER = preload("res://scenes/item/game_scenes_item/ladder.tscn")

## 僵王博士战斗场景（图鉴卡片与详情页都用它）
## 🔴 这里必须写 `var ... = load()`，不能写 `const ... = preload()`：
##    global.gd 编译期就要读 `SceneRegistry.COIN_SILVER` 等成员 → 编译 Global 会顺手编译本脚本
##    → 本脚本 preload 僵王场景 → 僵王脚本要 Global.ZombieInfo → Global 还在编译 → Cyclic reference。
##    改成 var，初始化表达式在**节点实例化时**才执行（autoload 在本脚本排 Global 之后），编译期链就断了。
## ✅ 时序仍是开机：autoload 一实例化就 load 完并常驻，所以打开图鉴、点僵王全程零加载
##    （参考项目把这份 preload 放在 global.tscn 的子节点 CharacterRegistry 里，同一个道理）。
var ZOMBIE_BOSS_SCENE: PackedScene = load("res://scenes/character/zombie_boss/zombie_boss_001_doctor.tscn")
