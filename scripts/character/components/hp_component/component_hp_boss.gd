extends HpComponent
class_name HpComponentBoss

## 僵王使用通用角色血量结构，但伤害统计应与普通僵尸一致。
## 在统一扣血入口记录“实际减少的血量”，避免过量伤害被多算。
func Hp_loss(
	attack_value: int,
	bullet_mode: Global.AttackMode = Global.AttackMode.Norm,
	is_drop_on_death = true,
	trigger_be_attack_SFX := true,
	is_drop_2 := true,
	element: int = Global.E_DamageElement.Normal,
	record_show_only: bool = false,
	suppress_damage_feedback: bool = false
):
	var hp_before: int = curr_hp
	var result = super.Hp_loss(
		attack_value,
		bullet_mode,
		is_drop_on_death,
		trigger_be_attack_SFX,
		is_drop_2,
		element,
		record_show_only,
		suppress_damage_feedback
	)
	if not suppress_damage_feedback:
		Global.record_zombie_damage(hp_before - curr_hp)
	return result
