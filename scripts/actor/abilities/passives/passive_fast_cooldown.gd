class_name PassiveFastCooldown extends PassiveEffect

@export_range(0.0, 1.0, 0.01) var damage_reduction := 0.25


func _bind() -> void:
	incoming_multiplier_changed.emit(1.0 - damage_reduction)
