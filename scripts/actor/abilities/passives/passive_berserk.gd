class_name PassiveBerserk extends PassiveEffect

@export_range(0.0, 2.0, 0.01) var outgoing_damage_bonus := 0.4
@export_range(0.0, 1.0, 0.01) var incoming_damage_bonus := 0.2


func _bind() -> void:
	outgoing_multiplier_changed.emit(1.0 + outgoing_damage_bonus)
	incoming_multiplier_changed.emit(1.0 + incoming_damage_bonus)
