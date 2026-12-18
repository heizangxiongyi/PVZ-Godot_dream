extends Plant000Base
class_name Plant032MagnetShroom

const DEMAGNETIZATION_SECONDS := 10.0
const StormCharge := preload("res://scripts/fx/storm_charge.gd")

# Anim_face 贴图以左上角为原点，取两极之间的空隙中心。
const POLE_GAP_CENTER := Vector2(60, 40)

@onready var _magnet_face: Sprite2D = $Body/BodyCorrect/Anim_face
@onready var magnet_component: MagnetComponent = $MagnetComponent

@export_group("动画状态")
@export var is_attack:=false

## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	add_to_group(&"storm_magnets")
	magnet_component.signal_attack_start.connect(func():is_attack=true)
	magnet_component.signal_attack_cd_end.connect(func():is_attack=false)

	signal_update_speed.connect(magnet_component.owner_update_speed)


func get_pole_gap_center() -> Vector2:
	return _magnet_face.to_global(POLE_GAP_CENTER)


func demagnetize_by_lightning(charge: StormCharge) -> void:
	# 失磁只禁用磁力。咖啡豆和昼夜切换只影响睡眠，不能提前恢复磁性。
	charge.lifetime = DEMAGNETIZATION_SECONDS
	charge.discharged.connect(_recover_magnetism, CONNECT_ONE_SHOT)
	magnet_component.disable_component(ComponentNormBase.E_IsEnableFactor.Character)
	magnet_component.release_iron()


func _recover_magnetism() -> void:
	if not is_death and not is_queued_for_deletion():
		magnet_component.enable_component(ComponentNormBase.E_IsEnableFactor.Character)

