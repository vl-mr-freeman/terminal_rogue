class_name PassiveWoundedSpeed extends PassiveEffect

@export_range(0.0, 2.0, 0.01) var missing_health_speed_bonus := 0.4


func _bind() -> void:
	_health.health_changed.connect(_on_health_changed)
	_emit_speed(_health.health, _health.health_max)


func _on_health_changed(current: float, max_value: float) -> void:
	_emit_speed(current, max_value)


func _emit_speed(current: float, max_value: float) -> void:
	var missing := 1.0 - clampf(current / maxf(max_value, 0.001), 0.0, 1.0)
	var multiplier := 1.0 + missing_health_speed_bonus * missing
	speed_multiplier_changed.emit(multiplier)
	weapon_speed_multiplier_changed.emit(multiplier)
