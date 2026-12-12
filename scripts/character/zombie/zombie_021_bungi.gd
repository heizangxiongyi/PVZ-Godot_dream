extends Zombie000Base
class_name Zombie021Bungi

## 偷盗的植物的容器节点
@onready var bungi_container: Node2D = $Body/BodyCorrect/BungiContainer

@onready var body_correct: Node2D = $Body/BodyCorrect
## 颤动节点基准位置，供火苗等特效挂载时反推偏移
var effect_follow_base_pos: Vector2
var body_correct_base_pos: Vector2
var effect_follow_pos_base: Vector2

@onready var zombie_bungi_body: Sprite2D = $Body/BodyCorrect/Zombie_bungi_body

func _ready() -> void:
	super()
	body_correct_base_pos = body_correct.position
	effect_follow_pos_base = zombie_bungi_body.position
	effect_follow_base_pos = body_correct_base_pos + effect_follow_pos_base
## 绳子节点修改父节点,起飞时使用不同的body
@onready var bungee_cords: Node2D = $Body/BodyCorrect/Zombie_bungi_body/BungeeCords
@onready var zombie_bungi_body_2: Sprite2D = $Body/BodyCorrect/Zombie_bungi_body2
## 靶子,偷盗植物时隐藏
@onready var bungee_target: Sprite2D = $BungeeTarget

@export_group("动画状态")
@export var is_drop_end := false
@export var is_grab := false
## 被保护伞摊开
@export var is_umbrella_raise := false
## 蹦极僵尸所在PlantCell
var plant_cell:PlantCell
var boss_rope_anchor: Marker2D
signal signal_steal_finished

static var boss_rope_texture: Texture2D
var boss_rope: Line2D


func _process(_delta: float) -> void:
	if is_instance_valid(boss_rope):
		_update_boss_rope()


func _create_boss_rope() -> void:
	# 普通蹦极仍沿用原有绳段。博士召唤的蹦极使用手和身体之间的一根绳。
	bungee_cords.hide()
	boss_rope = Line2D.new()
	boss_rope.name = "BossRope"
	if boss_rope_texture == null:
		# 绳贴图沿纵向绘制，Line2D 沿 U 轴平铺。
		var rope_segment: Sprite2D = bungee_cords.get_node("BungeeCord")
		var rope_image := rope_segment.texture.get_image()
		rope_image.rotate_90(COUNTERCLOCKWISE)
		boss_rope_texture = ImageTexture.create_from_image(rope_image)
	boss_rope.texture = boss_rope_texture
	boss_rope.width = boss_rope_texture.get_height()
	boss_rope.texture_mode = Line2D.LINE_TEXTURE_TILE
	boss_rope.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	boss_rope.antialiased = true
	boss_rope.z_as_relative = false
	boss_rope.z_index = 3999
	boss_rope.add_point(Vector2.ZERO)
	boss_rope.add_point(Vector2.ZERO)
	add_child(boss_rope)
	_update_boss_rope()


func _update_boss_rope() -> void:
	if not is_instance_valid(boss_rope_anchor) or not boss_rope_anchor.is_inside_tree():
		boss_rope.hide()
		return
	var hand_position := boss_rope_anchor.global_position
	var harness_position := bungee_cords.global_position
	boss_rope.visible = harness_position.y > hand_position.y
	boss_rope.set_point_position(0, boss_rope.to_local(hand_position))
	boss_rope.set_point_position(1, boss_rope.to_local(harness_position))


func ready_norm():
	super()
	## 僵尸本体自始至终压在植物之下（始终植物盖住僵尸）。
	## 原本这行写在入场下落完成、再等 2 秒之后（紧挨 is_grab），于是僵尸刚落地时
	## 还显示在植物之上，只有快要被偷走时才沉到植物底下 —— 就是用户看到的"突然被盖住"。
	## 行容器给僵尸的基准是 row*50+30、植物是 row*50+10，-50 后落点 row*50-20：
	## 低于本行全部植物，仍高于上一行植物（row*50-40），只被自己这一行的植物遮挡。
	## 靶子 BungeeTarget 挂在根节点、z_index=1，不受 body 影响，仍在植物之上。
	body.z_index -= 50
	if not is_instance_valid(boss_rope_anchor):
		# 地面阴影是身体的兄弟节点，需要单独压到植物下面。
		shadow.z_index -= 50
	## 如果没有plant_cell,报错
	if not is_instance_valid(plant_cell):
		printerr("当前蹦极僵尸没有plant_cell")
	## 蹦极僵尸初始化时先禁用受击组件
	hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.Character)

	body_correct.position.y -= 600
	if is_instance_valid(boss_rope_anchor):
		bungee_target.hide()
		_create_boss_rope()
	else:
		bungee_target.position.y -= 600
		var tween_bungee_target = create_tween()
		tween_bungee_target.tween_property(bungee_target, "position:y", bungee_target.position.y + 600, 0.5)
		await get_tree().create_timer(2, false).timeout
	var tween = create_tween()
	tween.set_parallel()
	# 在动画进行到 2.5 秒时调用函数
	tween.tween_callback(func():is_drop_end = true).set_delay(1.8)
	tween.tween_callback(hurt_box_component.enable_component.bind(ComponentNormBase.E_IsEnableFactor.Character)).set_delay(1.3)
	tween.tween_property(body_correct, "position:y", body_correct.position.y+600, 2).set_trans(Tween.TRANS_BACK)
	#.set_ease(Tween.EASE_OUT)
	await tween.finished
	await get_tree().create_timer(2.0).timeout
	is_grab = true

func ready_show():
	super()
	bungee_target.visible = false
	shadow.visible = false

## 偷盗植物,开始起飞
func raise_start():
	## 保护伞会跳过抓取动画，直接起飞时也要把绳子接到起飞用的身体节点。
	update_bungee_cords_parent()
	## 如果没有被摊开,偷盗植物
	if not is_umbrella_raise:
		bungi_plant_cell(plant_cell)
	bungee_target.visible = false
	## 禁用受击组件
	hurt_box_component.disable_component(ComponentNormBase.E_IsEnableFactor.Character)
	var tween = create_tween()
	tween.tween_property(body_correct, "position:y", body_correct.position.y-600, 1.0)
	tween.set_parallel()
	tween.tween_property(shadow, ^"scale", Vector2.ZERO, 0.5)

	await tween.finished
	signal_steal_finished.emit()
	## 成功升出屏幕后属于离场清除：照常死亡并从管理器移除，但不飘伤害数字，也不计入伤害统计。
	is_death = true
	is_can_death_language = false
	hp_component.Hp_loss_death(false, false, true)
	queue_free()

## 偷盗植物
func bungi_plant_cell(p_c:PlantCell):
	if is_instance_valid(p_c):
		var plant_body_copy :Node2D= p_c.be_bungi()
		if plant_body_copy != null:
			#GlobalUtils.child_node_change_parent(plant_body_copy, bungi_container)
			plant_body_copy.reparent(bungi_container)

## 修改绳子父节点
func update_bungee_cords_parent():
	if bungee_cords.get_parent() != zombie_bungi_body_2:
		bungee_cords.reparent(zombie_bungi_body_2)


## 角色死亡
func character_death():
	super()
	queue_free()

## 被保护伞摊开
func be_umbrella_leaf():
	is_umbrella_raise = true
