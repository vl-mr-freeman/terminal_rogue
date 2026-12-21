extends Node

signal health_changed(current: float, max_value: float)

signal protection_changed(current: float, max_value: float)

signal ammo_changed(current: int, max_value: int)

signal reload_started(duration: float)

signal reload_finished

signal reload_timing_changed(duration: float, remaining: float)

signal ability_changed(reward_id: String, icon: Texture2D)

signal ability_charge_changed(current: float, max_value: float)

signal passive_changed(icon: Texture2D, active: bool)

signal died

signal inventory_reported(weapon_paths: PackedStringArray, passive_scene_path: String, has_ability: bool)

signal run_restored(health: float, weapon_paths: PackedStringArray, passive_path: String)

signal joystick_moved(direction: Vector2)


func emit_health_changed(current: float, max_value: float) -> void:
	health_changed.emit(current, max_value)


func emit_protection_changed(current: float, max_value: float) -> void:
	protection_changed.emit(current, max_value)


func emit_ammo_changed(current: int, max_value: int) -> void:
	ammo_changed.emit(current, max_value)


func emit_reload_started(duration: float) -> void:
	reload_started.emit(duration)


func emit_reload_finished() -> void:
	reload_finished.emit()


func emit_reload_timing_changed(duration: float, remaining: float) -> void:
	reload_timing_changed.emit(duration, remaining)


func emit_ability_charge_changed(current: float, max_value: float) -> void:
	ability_charge_changed.emit(current, max_value)


func emit_passive_changed(icon: Texture2D, active: bool) -> void:
	passive_changed.emit(icon, active)


func emit_died() -> void:
	died.emit()


func emit_inventory_reported(
	weapon_paths: PackedStringArray, passive_scene_path: String, has_ability: bool
) -> void:
	inventory_reported.emit(weapon_paths, passive_scene_path, has_ability)


func emit_run_restored(health: float, weapon_paths: PackedStringArray, passive_path: String) -> void:
	run_restored.emit(health, weapon_paths, passive_path)


func emit_joystick_moved(direction: Vector2) -> void:
	joystick_moved.emit(direction)
