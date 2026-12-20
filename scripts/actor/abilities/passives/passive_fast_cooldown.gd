class_name PassiveFastCooldown extends PassiveEffect

@export_range(0.0, 1.0, 0.01) var recharging_damage_reduction := 0.25


func _bind() -> void:
	_ability.phase_changed.connect(_on_ability_phase)
	_emit()


func _on_ability_phase(_active: bool, _recharging: bool) -> void:
	_emit()


func _emit() -> void:
	var reduction := recharging_damage_reduction if _ability.recharging else 0.0
	incoming_multiplier_changed.emit(1.0 - reduction)
