extends Node2D
class_name DoomShroomCrater

#陆地白天、黑夜
#泳池白天、黑夜
#屋顶中间、左边

## 当前坑洞（屋顶时为唯一节点；陆地/泳池时指向白天节点）
var curr_crater:Node2D
var curr_crater_0:Sprite2D
var curr_crater_1:Sprite2D
## 白天版、黑夜版节点（仅陆地/泳池使用，通过透明度交叉淡入淡出）
var _day_node:Node2D = null
var _night_node:Node2D = null
@export var creater_time := 180.0

func init_crater(cell_type:int, plant_cell:PlantCell=null):
	## 根据传入索引确定地形组：0/1陆地，2/3泳池，4屋顶中间，5屋顶左边
	match cell_type:
		0, 1:
			_day_node = get_child(0)
			_night_node = get_child(1)
		2, 3:
			_day_node = get_child(2)
			_night_node = get_child(3)
		4:
			curr_crater = get_child(4)
		5:
			## 屋顶左边：动态创建黑夜版（复制白天版结构，贴图换为crater_roof_left_dark），放下层不透明
			curr_crater = get_child(5)
			_night_node = curr_crater.duplicate()
			_night_node.get_child(0).texture = load("res://assets/image/main_game_item/crater_roof_left_dark.png")
			_night_node.get_child(1).texture = load("res://assets/image/main_game_item/crater_roof_left_dark.png")
			add_child(_night_node)
			move_child(_night_node, curr_crater.get_index())
			_day_node = curr_crater

	if _day_node != null:
		## 陆地/泳池：黑夜节点在下始终不透明垫底，白天节点在上通过透明度渐变
		curr_crater = _day_node
		_night_node.visible = true
		_day_node.visible = true
		_night_node.z_index = 0
		_day_node.z_index = 1
		curr_crater_0 = _day_node.get_child(0)
		curr_crater_1 = _day_node.get_child(1)
		curr_crater_0.visible = true
		## 黑夜节点初始阶段也显示
		_night_node.get_child(0).visible = true
		_update_daynight_blend()
	else:
		## 屋顶：只显示一个节点，不随昼夜变化
		curr_crater.visible = true
		curr_crater_0 = curr_crater.get_child(0)
		curr_crater_1 = curr_crater.get_child(1)
		curr_crater_0.visible = true

	await get_tree().create_timer(creater_time/2).timeout
	## 切换到淡化阶段
	curr_crater_0.visible = false
	curr_crater_1.visible = true
	if _night_node != null:
		_night_node.get_child(0).visible = false
		_night_node.get_child(1).visible = true

	await get_tree().create_timer(creater_time/2).timeout

	curr_crater_1.visible = false
	if _night_node != null:
		_night_node.get_child(1).visible = false
	plant_cell.delete_crater_update_plant_cell_data()

	queue_free()

## 每帧根据昼夜系数更新白天/黑夜节点透明度（陆地/泳池弹坑）
func _process(_delta:float) -> void:
	if _day_node != null:
		_update_daynight_blend()

## 黑夜节点始终不透明垫底，白天节点（上层）透明度=昼夜系数，逐渐露出底色
func _update_daynight_blend() -> void:
	if not is_instance_valid(Global.main_game):
		return
	var f:float = Global.main_game._daynight_factor
	_day_node.modulate.a = f
	_night_node.modulate.a = 1.0
