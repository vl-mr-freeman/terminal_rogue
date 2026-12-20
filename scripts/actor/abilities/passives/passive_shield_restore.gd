class_name PassiveShieldRestore extends PassiveEffect

@export_range(0.0, 1.0, 0.01) var shield_kill_restore_ratio := 0.08


func _bind() -> void:
	_health.killed.connect(_on_killed)


func _on_killed(target: ActorHealth, _allow_chain: bool) -> void:
	if not target.is_in_group("Enemy") or _health.protection >= _health.protection_max:
		return
	var depleted := _health.protection <= 0.0
	heal_requested.emit(0.0, _health.protection_max * shield_kill_restore_ratio)
	if depleted:
		shield_restored.emit()
