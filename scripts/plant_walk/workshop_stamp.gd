extends RefCounted
## 地面和建筑分层粘贴。预览与提交调用同一个合并函数。
const Store := preload("res://scripts/plant_walk/workshop_store.gd")
enum Layer { ALL, GROUND, BUILDINGS, WIRES }
const MODES := ["整块覆盖","只铺地面","叠加建筑","只铺导线"]


static func merge(item: Array, layer: Layer, current: Array, spawn: bool) -> Array:
	var result := current.duplicate()
	if current.size() >= 4:
		var mask: int = item[4] if item.size() == 5 else 0
		if layer == Layer.ALL:
			result[3] = mask
		elif layer in [Layer.BUILDINGS,Layer.WIRES]:
			result[3] = current[3] | mask
	if layer in [Layer.ALL,Layer.GROUND]:
		result[0] = item[1]
	if not spawn and layer in [Layer.ALL,Layer.BUILDINGS] and (layer == Layer.ALL or item[2] or item[3] != ""):
		result[1] = item[2]
		result[2] = item[3]
	# 分层粘贴冲突时保留原格，预览会标红。
	return result if Store.can_place(result[0],spawn or result[1] or result[2] != "") else []


## 样板与玩家图纸使用相同的单元结构。物件只记编号，不包含试玩状态。
static func examples() -> Array[Dictionary]:
	return [
		_design("池畔木桥",["fkpppkf","kkwwwkk","fkpppkf"],{}),
		_design("花园门廊",["ffmff","bbmbb","gcmcg","ggcgg"],{
			Vector2i(0,1):"#", Vector2i(1,1):"#", Vector2i(2,1):"gate1",
			Vector2i(3,1):"#", Vector2i(4,1):"#", Vector2i(1,2):"lever1"}),
		_design("双锁庭院",["bbkbb","fkkkf","gkgkg","gkgkg"],{
			Vector2i(0,0):"#", Vector2i(1,0):"#", Vector2i(2,0):"gate2",
			Vector2i(3,0):"#", Vector2i(4,0):"#", Vector2i(1,1):"plate2",
			Vector2i(3,1):"plate2", Vector2i(1,2):"box", Vector2i(3,2):"box"}),
	]


static func _design(title: String, rows: Array[String], pieces: Dictionary) -> Dictionary:
	var size := Vector2i(rows[0].length(),rows.size())
	var cells := []
	for y in size.y:
		for x in size.x:
			var p := Vector2i(x,y)
			var piece: String = pieces.get(p,"")
			cells.append([p,rows[y][x],piece == "#","" if piece == "#" else piece])
	return {"name":title,"size":size,"cells":cells}
