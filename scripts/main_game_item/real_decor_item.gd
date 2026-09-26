extends Node2D
class_name RealDecorItem

## 装饰道具跟随鼠标（浇水壶/肥料/杀虫剂/音乐盒）
## 是否启用多植物碰撞高亮（仅浇水壶用 true，其他用 false 走单格子悬停高亮）
@export var use_multi_highlight: bool = false
## 碰撞圈半径：物理 Area2D 圆形检测，范围内植物同时高亮（仅 use_multi_highlight=true 时生效）
@export var highlight_radius: float = 80.0
## 碰撞圆心偏移：用于对齐美术水圈（Reticle）的位置
@export var collision_offset: Vector2 = Vector2(0, 12)
var is_using := false
## 当前高亮的植物列表（仅多高亮模式使用）
var highlighted_plants: Array = []
## 物理碰撞检测 Area2D（仅多高亮模式创建）
var _collision_area: Area2D

func _ready() -> void:
	if use_multi_highlight:
		## 创建碰撞检测 Area2D（检测层15=16384，即植物格子的装饰碰撞层，避开所有已用层）
		_collision_area = Area2D.new()
		_collision_area.collision_layer = 0
		_collision_area.collision_mask = 16384
		_collision_area.monitoring = false
		_collision_area.position = collision_offset
		_collision_area.area_entered.connect(_on_area_entered)
		_collision_area.area_exited.connect(_on_area_exited)
		add_child(_collision_area)
		var shape_owner = CollisionShape2D.new()
		var circle = CircleShape2D.new()
		circle.radius = highlight_radius
		shape_owner.shape = circle
		_collision_area.add_child(shape_owner)

func _process(_delta: float) -> void:
	if is_using:
		global_position = get_global_mouse_position()

## 碰撞圈进入格子：高亮该格子最上层植物
func _on_area_entered(area: Area2D) -> void:
	if not is_using or not is_instance_valid(area):
		return
	var cell = area.get_parent()
	if cell == null or not cell.has_method("return_top_plant"):
		return
	var plant = cell.return_top_plant()
	if plant and is_instance_valid(plant) and not highlighted_plants.has(plant):
		highlighted_plants.append(plant)
		plant.be_shovel_look()

## 碰撞圈离开格子：取消该格子植物的高亮
func _on_area_exited(area: Area2D) -> void:
	if not is_using or not is_instance_valid(area):
		return
	var cell = area.get_parent()
	if cell == null:
		return
	for p in highlighted_plants.duplicate():
		if not is_instance_valid(p):
			highlighted_plants.erase(p)
			continue
		if p.plant_cell == cell:
			highlighted_plants.erase(p)
			p.be_shovel_look_end()

func change_is_using(value:bool) -> void:
	is_using = value
	visible = value
	if not value:
		## 先清除所有高亮，再关闭碰撞检测，避免 area_exited 回调操作已清理的状态
		_clear_highlights()
	if use_multi_highlight and _collision_area:
		_collision_area.monitoring = value

## 收回道具时清除所有高亮
func _clear_highlights() -> void:
	for p in highlighted_plants.duplicate():
		if is_instance_valid(p):
			p.be_shovel_look_end()
	highlighted_plants.clear()

## 返回第一个高亮的植物（点击草坪时用于确定浇水目标，仅多高亮模式有效）
func get_first_highlighted_plant() -> Plant000Base:
	for p in highlighted_plants:
		if is_instance_valid(p):
			return p
	return null
