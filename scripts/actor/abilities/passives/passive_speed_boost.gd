class_name PassiveSpeedBoost extends PassiveEffect

@export_range(0.0, 2.0, 0.01) var speed_bonus := 0.2


func _bind() -> void:
	speed_multiplier_changed.emit(1.0 + speed_bonus)
