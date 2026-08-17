extends Plant000Base
class_name Plant044Cattail

@onready var attack_component: AttackComponentBulletTrack = $AttackComponent


## 初始化正常出战角色信号连接
func ready_norm_signal_connect():
	super()
	signal_update_speed.connect(attack_component.owner_update_speed)

func on_take_out_plant_cell(_plant_cell: PlantCell):
	attack_component.disable_component(ComponentNormBase.E_IsEnableFactor.Global)

func on_move_to_new_plant_cell(_old_plant_cell: PlantCell, _new_plant_cell: PlantCell):
	attack_component.enable_component(ComponentNormBase.E_IsEnableFactor.Global)
	if is_instance_valid(attack_component.detect_component_global):
		attack_component.detect_component_global.enable_component(ComponentNormBase.E_IsEnableFactor.Global)
