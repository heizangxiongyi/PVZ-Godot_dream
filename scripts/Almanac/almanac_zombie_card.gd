extends Control
class_name AlmanacZombieCard

@onready var almanac_zombie_card_bg: TextureRect = $AlmanacZombieCardBg

var zombie_type:Global.ZombieType

signal signal_card_click

## 卡框尺寸（与场景 custom_minimum_size 一致）
const CARD_SIZE := Vector2(75, 75)
## 图鉴小卡里复制出来的拆件树统一放大倍数
const CARD_CHARACTER_SCALE := 1.6
## 僵王在图鉴小卡里的额外位移，**按屏幕像素填**（内部会除以 CARD_CHARACTER_SCALE 换算成节点单位）
## 正数向右 / 向下。只影响图鉴那张 75×75 的小卡，all_cards.tscn 里的游戏卡完全不受影响。
const BOSS_CARD_ICON_OFFSET_PX := Vector2(13.0, 0.0)
## 僵王在 all_zombie_card_prefabs 里已有一张静态卡（all_cards.tscn 的 ZombieCards/Card26，
## 内容是 Almanac_ZombieBoss.png 的单张 Sprite2D），所以走上面的统一分支即可。
## 下面的实例化兜底只在 prefab 表里查不到该类型时才会走到。
## ⚠️ 这里刻意用 load() 而不是 preload：boss 脚本在类型标注里直接引用 Global，
## preload 会和 autoload 的解析顺序打起来（循环引用）。
const BOSS_SCENE_PATH := "res://scenes/character/zombie_boss/zombie_boss_001_doctor.tscn"

func _ready() -> void:
	if AllCards.all_zombie_card_prefabs.has(zombie_type):
		var zombie_card:Card = AllCards.all_zombie_card_prefabs[zombie_type]
		var character_static:Node2D = zombie_card.character_static.duplicate()
		almanac_zombie_card_bg.add_child(character_static)
		character_static.scale = Vector2(CARD_CHARACTER_SCALE, CARD_CHARACTER_SCALE)
		var icon_pos := Vector2(40, 50)
		if zombie_type == Global.ZombieType.Z026Boss:
			icon_pos += BOSS_CARD_ICON_OFFSET_PX / CARD_CHARACTER_SCALE
		character_static.position = icon_pos
	else:
		_spawn_scene_icon()

## 没有卡片拆件的僵尸（目前只有僵王）：直接实例化场景，按包围盒缩进卡框。
func _spawn_scene_icon() -> void:
	var zombie = (load(BOSS_SCENE_PATH) as PackedScene).instantiate()
	## 🔴 ZB000Base 没有 init_zombie：它的 _ready 按 character_init_type 分派，
	##    必须在 add_child 之前设成 IsShow 才会走 ready_show()（不启动战斗状态机）。
	zombie.character_init_type = Character000Base.E_CharacterInitType.IsShow
	almanac_zombie_card_bg.add_child(zombie)
	hide_boss_background(zombie)
	fit_character_in_area(zombie, CARD_SIZE, CARD_SIZE * 0.5, 4.0)

## 僵王场景自带全屏背景图和地面阴影，图鉴里必须关掉，否则会盖住卡框/展示底板。
static func hide_boss_background(character: Node) -> void:
	for node_name in ["Background5", "Shadow"]:
		var n: Node = character.get_node_or_null(node_name)
		if n is CanvasItem:
			(n as CanvasItem).visible = false

## 把（可能很大的）角色按「可见 Sprite 的包围盒」缩放进 area 并居中。
## 必须同步调用：实例化后 _ready 已跑完，此时量到的就是展示姿势。
## scale_mul：在「刚好装进 area」的结果上再乘一个倍数（1.2 = 放大 1.2 倍，超出部分由图鉴画面裁剪）
static func fit_character_in_area(character: Node2D, area_size: Vector2, area_center: Vector2, padding: float, scale_mul: float = 1.0) -> void:
	character.scale = Vector2.ONE
	var rect := visible_sprite_rect(character)
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var usable := area_size - Vector2(padding, padding) * 2.0
	var fit: float = minf(usable.x / rect.size.x, usable.y / rect.size.y) * scale_mul
	character.scale = Vector2(fit, fit)
	character.position = area_center - (rect.position + rect.size * 0.5) * fit

## 统计所有可见 Sprite2D 的并集，坐标相对 root 原点（与 root.position 无关）。
## 🔴 用节点自身的 visible 判断、不用 is_visible_in_tree()：图鉴的僵尸页 _ready 时整体还是隐藏的
##    （visible=false），用 is_visible_in_tree() 会一个 sprite 都量不到，fit 直接失效。
##    遇到隐藏节点必须连它的子树一起跳过（僵王的 Background5 / Shadow 就是靠这个排除的）。
static func visible_sprite_rect(root: Node2D) -> Rect2:
	var origin: Vector2 = root.global_position
	var rect := Rect2()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		for c in n.get_children():
			stack.append(c)
		if not (n is Sprite2D):
			continue
		var sp := n as Sprite2D
		if sp.texture == null:
			continue
		var sz: Vector2 = sp.texture.get_size() * sp.global_scale
		var pos: Vector2 = (sp.global_position - origin) - (sz * 0.5 if sp.centered else Vector2.ZERO)
		var r := Rect2(pos, sz)
		if first:
			rect = r
			first = false
		else:
			rect = rect.merge(r)
	return rect

func init_almanac_zombie_card(curr_zombie_type:Global.ZombieType):
	zombie_type = curr_zombie_type

func _on_button_pressed() -> void:
	signal_card_click.emit()
