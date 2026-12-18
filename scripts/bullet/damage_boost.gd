extends RefCounted

## 增伤归属和未强化伤害所占的份额。新增的溅射份额为零。
var source: StringName
var base_fraction: float

func _init(key: StringName, original_fraction: float):
	source = key
	base_fraction = original_fraction
