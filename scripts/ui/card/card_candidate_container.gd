extends CardBase
## 被选择的卡片，卡片被选后留在备选卡槽的卡片
class_name CardCandidateContainer

## 备选卡片的选择卡片
var card:Card

func _ready() -> void:
	super()
	card_id = card.card_id
	sun_cost = card.sun_cost
	var character_static_node = card.character_static.duplicate()
	card_bg.add_child(character_static_node)
	## 根据卡片类型设置容器自身的背景（卡片被选走后显示这个背景）
	if card != null and card.card_plant_type != Global.PlantType.Null:
		var condition = Global.get_plant_info(card.card_plant_type, Global.PlantInfoAttribute.PlantConditionResource)
		if condition != null and condition.is_purple_card:
			curr_card_gb = E_CardBg.CB02Purple
			card_bg.texture = CradBgMap[curr_card_gb]

## 添加到场景树之前初始化备选卡片
func init_card_in_seed_chooser(curr_card:Card):
	self.card = curr_card
	add_child(curr_card)
	curr_card.card_candidate_container = self
