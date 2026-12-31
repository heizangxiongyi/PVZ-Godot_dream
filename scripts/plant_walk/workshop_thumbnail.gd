extends Control
## 图纸库缩略图只绘制静态图块，不创建另一个游戏场景。
const Wiring := preload("res://scripts/plant_walk/workshop_wiring.gd")
const Ground := preload("res://scripts/plant_walk/garden_ground.gd")
const Props := preload("res://scripts/plant_walk/workshop_props.gd")
var data: Dictionary
var tiles := {}
var links := {}


func _init(source: Dictionary) -> void:
	data = source
	for item: Array in source.get("cells",[]):
		if item.size() == 5:
			links[item[0]] = item[4]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(88,58)


func _draw() -> void:
	if data.is_empty():
		return
	var cells: Vector2i = data.size
	var unit := minf(size.x/cells.x,size.y/cells.y)
	var origin := (size - Vector2(cells)*unit)*0.5
	for item: Array in data.cells:
		var rect := Rect2(origin+Vector2(item[0])*unit,Vector2.ONE*unit)
		var key: String = item[1]
		if not tiles.has(key):
			tiles[key] = Ground.preview(key)
		draw_texture_rect(tiles[key],rect,false)
		if item.size() == 5:
			Wiring.draw_mini(self,rect,item[4],links,item[0])
		if item[2]:
			draw_rect(rect,Color("#9b452b"))
			draw_rect(Rect2(rect.position,Vector2(unit,unit*0.3)),Color("#ffe0a2"))
		elif item[3] != "":
			draw_texture_rect(Props.icon(item[3]),rect,false)
