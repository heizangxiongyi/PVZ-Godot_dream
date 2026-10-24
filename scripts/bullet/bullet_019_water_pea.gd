extends BulletLinear000Base
class_name Bullet019WaterPea

## 命中后僵尸湿身持续时间
@export var wet_time: float = 5.0

func _ready() -> void:
	super()
	damage_element = Global.E_DamageElement.Water

func attack_once(enemy:Character000Base):
	super(enemy)
	if enemy is Character000Base:
		enemy.be_wet(wet_time, true)
