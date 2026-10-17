extends Node2D

## 叶绿素藤蔓环（常驻装饰）的三件事：
##   1. 亮度保护 —— 抵消植物施肥大招时的 modulate 提亮
##   2. 相框悬停光标 —— 鼠标移上叉号/相框时变成手型
##   3. 卡槽遮罩 —— 把环伸进选卡槽区域的那部分像素裁掉（见第三段）
##
## 为什么这三件事都写在这里：它们都要求「每帧」跑一次，合并到同一个 _process 里，
## 不用为光标再挂一个子节点、再开一个 _process。

# ============================ 一、亮度保护 ============================
##
## 背景：藤蔓环挂在植物节点下，而植物的 modulate 在施肥大招时会被
## plant_000_base.gd:327 设成 Color(1.5, 1.5, 1.5, 1)，结束时恢复 Color(1, 1, 1, 1)。
## Godot 的 modulate 是**向下相乘给所有子节点**的，所以环会被植物一起提亮 —— 这不合预期。
##
## 做法：把父级植物带来的倍率除掉，让环的最终亮度恒定 = 场景里设定的 modulate。
## → 想改环的亮度，改场景里 VineRing 的 modulate（编辑器里直接调），不要改这个脚本。
##
## 为什么用「每帧比对」而不是信号：植物没有大招开始/结束的信号，且 modulate 可能被
## 别处改动。这里只在父级倍率真的变化时才重新赋值，稳定时每帧只做一次浮点比较。

## 基准亮度：_ready 时从场景设定的 modulate 读入，作为唯一真相来源
var _base_modulate: Color = Color.WHITE
## 上一次见到的父级 modulate，没变就跳过赋值
var _last_parent_modulate: Color = Color(-1, -1, -1, -1)

# ============================ 二、相框悬停光标 ============================
##
## 为什么要自己算、不能用 Button 自带的 mouse_default_cursor_shape：
##
## Godot 的 GUI 拾取是**按节点树顺序**遍历的，**不看 z_index**，谁在树里靠后就先被检查、
## 命中就立刻返回。而藤蔓环的相框分布在半径 120×0.8 = 96px 处，格子只有 76×95 ——
## 相框实际上伸到了邻居格子上面。于是「下面那一行」的格子 Button 会先被命中，
## 把鼠标事件吃掉，6 点方向的相框 Button 永远轮不到（鼠标移上去毫无反应）。
## 左边/上边的相框没事，是因为它们的邻居格子更早创建，反而排在后面被检查。
##
## 所以这里改成：由藤蔓环自己按几何位置判断鼠标在不在相框上，直接驱动系统光标。
## 好处是完全不受格子创建顺序影响，四个方向行为一致。
##
## 判断用的矩形直接取相框下那个 Button 的 get_rect()，不另写一份尺寸常量，
## 以后改相框大小只改场景就行。

## 相框节点名前缀（和 chlorophyll_vine_ring.gd 里的保持一致）
const BADGE_NAME_PREFIX := "相框"
## 每个相框下的空心 Button（尺寸 = 贴图尺寸），只用来提供矩形/将来接点击
const BADGE_HIT_NODE := "Button"

## 当前是否处于「鼠标压在相框上」的状态，用于只在状态切换时改动光标
var _badge_hovering: bool = false

# ============================ 三、卡槽遮罩 ============================
##
## 问题：环的 z_index 是 999，而卡槽所在画布游戏中是 layer = -1，
## 所以第一行植物上的环会压在卡槽木板上。
##
## 做法：不降层级（降了就全被植物/僵尸挡住），改成让环「自己少画一块」——
## 像素落在卡槽屏幕矩形里就丢弃，看起来像钻进了卡槽底下。
## 僵尸、植物、卡槽完全不受影响，因为它们的绘制没经过这个材质。
##
## 真正裁像素的是 shaders/my_shader/vine_card_slot_mask.gdshader，
## 这里只负责每帧把 CardSlotVineMask 算好的矩形推进材质（值没变就不推）。
##
## 注意：环体和 4 个相框共用同一个 ShaderMaterial（场景里的 SubResource），
## 所以四个相框也会一起被裁 —— 视觉上才是「整串藤蔓都钻到卡槽底下」，
## 不会出现「环没了但相框浮在卡槽上面」的怪画面。

## 需要写入遮罩参数的 Sprite（环体 + 4 个相框）
var _mask_sprites: Array[Sprite2D] = []
## 上一次写进材质的参数，用于跳过重复写入
var _last_mask_uv: Vector4 = Vector4(-1e9, -1e9, -1e9, -1e9)
var _last_mask_on: bool = false


func _ready() -> void:
	_base_modulate = modulate
	_collect_mask_sprites()
	## 相机/窗口缩放变化时也要重算，避免鼠标到相框的映射跑到旧坐标上
	get_viewport().size_changed.connect(_on_viewport_size_changed)

func _exit_tree() -> void:
	## 环被销毁时（植物被铲、场景切换）如果光标还停在手型，要还回去，否则光标会一直卡住
	if _badge_hovering:
		_badge_hovering = false
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

func _on_viewport_size_changed() -> void:
	## 换分辨率后鼠标坐标会跳一下，强制在下一帧重新判定
	_badge_hovering = false

func _process(_delta: float) -> void:
	_update_mask()
	_update_badge_cursor()
	_update_modulate_guard()

# ---------------------------------------------------------------- 卡槽遮罩

func _collect_mask_sprites() -> void:
	_mask_sprites.clear()
	var self_sprite := get_node_or_null("Sprite") as Sprite2D
	if self_sprite != null and self_sprite.material is ShaderMaterial:
		_mask_sprites.append(self_sprite)
	for child in get_children():
		if not child.name.begins_with(BADGE_NAME_PREFIX):
			continue
		var badge := child as Sprite2D
		if badge != null and badge.material is ShaderMaterial:
			_mask_sprites.append(badge)


func _update_mask() -> void:
	if _mask_sprites.is_empty():
		return
	var on: bool = CardSlotVineMask.mask_on
	var uv: Vector4 = CardSlotVineMask.mask_uv
	## 值没变就跳过：稳定状态下这里每帧只做一次比较，零 shader 写入
	if on == _last_mask_on and (not on or uv == _last_mask_uv):
		return
	_last_mask_on = on
	_last_mask_uv = uv
	for sp in _mask_sprites:
		var mat := sp.material as ShaderMaterial
		if mat == null:
			continue
		mat.set_shader_parameter("mask_enabled", on)
		if on:
			mat.set_shader_parameter("mask_rect_uv", uv)


## 屏幕坐标点是否落在卡槽遮罩矩形内（UV 空间比较）
func _is_in_card_slot_mask() -> bool:
	if not CardSlotVineMask.mask_on:
		return false
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return false
	var p: Vector2 = get_viewport().get_mouse_position()
	var u: float = p.x / vp.x
	var v: float = p.y / vp.y
	var m: Vector4 = CardSlotVineMask.mask_uv
	return u >= m.x and u <= m.z and v >= m.y and v <= m.w

# ---------------------------------------------------------------- 光标

func _update_badge_cursor() -> void:
	if _is_mouse_over_badge():
		_badge_hovering = true
		## 每帧重设，而不是只在进入时设一次：
		## 因为抢走 hover 的那个格子 Button 会在 hover 变化时把光标改回箭头，
		## 只设一次会被它盖掉，表现就是「手型闪一下又变回箭头」。
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	elif _badge_hovering:
		_badge_hovering = false
		_restore_cursor()

## 把光标还给引擎：按当前真正 hover 的控件自己的光标形状来设，不要一刀切设成箭头，
## 否则「从相框直接划到卡槽上」这一下会把卡槽的手型光标误清掉。
func _restore_cursor() -> void:
	var hovered: Control = get_viewport().gui_get_hovered_control()
	## Control.CursorShape 和 DisplayServer.CursorShape 是两套枚举，GDScript 里不能互相转换
	## （枚举也不能当函数强转），所以只区分项目里真正用到的两种：手型和箭头
	if hovered != null and hovered.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND)
	else:
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)

## 鼠标是否压在任意一个相框（叉号 + 三个相框）上
func _is_mouse_over_badge() -> bool:
	## 被卡槽遮罩裁掉的相框是「看不见的」，不能再让光标变手型，
	## 否则会出现「鼠标在卡槽上却显示手型、但什么都点不到」的幽灵热区
	if _is_in_card_slot_mask():
		return false
	for child in get_children():
		if not child.name.begins_with(BADGE_NAME_PREFIX):
			continue
		var hit := child.get_node_or_null(BADGE_HIT_NODE) as Control
		if hit == null or not hit.is_visible_in_tree():
			continue
		## get_local_mouse_position() 已经把父级（环）的缩放、相框自身的缩放都算进去了，
		## 返回的是「以控件左上角为原点」的坐标。
		## 注意别用 hit.get_rect()：它返回的是 Rect2(position, size)，position 是父坐标系的，
		## 直接拿去比本地鼠标会错位（这是个很容易踩的坑）。
		var lm: Vector2 = hit.get_local_mouse_position()
		var sz: Vector2 = hit.size
		if lm.x >= 0.0 and lm.y >= 0.0 and lm.x <= sz.x and lm.y <= sz.y:
			return true
	return false

# ---------------------------------------------------------------- 亮度

func _update_modulate_guard() -> void:
	var parent_item := get_parent() as CanvasItem
	if parent_item == null:
		return
	var pm: Color = parent_item.modulate
	if pm.is_equal_approx(_last_parent_modulate):
		return
	_last_parent_modulate = pm
	## 逐通道相除，抵消父级（植物）带来的提亮；0 会导致除零，给个极小值兜底
	modulate = Color(
		_base_modulate.r / maxf(pm.r, 0.0001),
		_base_modulate.g / maxf(pm.g, 0.0001),
		_base_modulate.b / maxf(pm.b, 0.0001),
		_base_modulate.a / maxf(pm.a, 0.0001),
	)
