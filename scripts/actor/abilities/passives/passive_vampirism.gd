class_name PassiveVampirism extends PassiveEffect

@export_range(0.0, 1.0, 0.01) var vampirism_max_health_ratio := 0.05


func _bind() -> void:
	_health.killed.connect(_on_killed)


func _on_killed(target: ActorHealth, _allow_chain: bool) -> void:
	if not target.is_in_group("Enemy") or _health.health >= _health.health_max:
		return
	heal_requested.emit(_health.health_max * vampirism_max_health_ratio, 0.0)
