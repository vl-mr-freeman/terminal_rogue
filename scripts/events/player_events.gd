extends Node

signal health_changed(current: float, max_value: float)

signal protection_changed(current: float, max_value: float)

signal ammo_changed(current: int, max_value: int)

signal reload_started(duration: float)

signal reload_finished

signal reload_timing_changed(duration: float, remaining: float)

signal ability_changed(reward_id: String, icon: Texture2D)

signal ability_charge_changed(current: float, max_value: float)

signal passives_changed(effects: Array[PassiveEffect])

signal debuffs_changed(active: Array[DebuffEffect])

signal died

signal inventory_reported(weapon_paths: PackedStringArray, passive_scene_paths: PackedStringArray, has_ability: bool)

signal run_restored(health: float, weapon_paths: PackedStringArray, passive_paths: PackedStringArray)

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


var _passive_effects: Array[PassiveEffect] = []


func emit_passives_changed(effects: Array[PassiveEffect]) -> void:
	_passive_effects = effects.duplicate()
	passives_changed.emit(_passive_effects)


func passive_effects() -> Array[PassiveEffect]:
	return _passive_effects


var _debuff_effects: Array[DebuffEffect] = []


func emit_debuffs_changed(active: Array[DebuffEffect]) -> void:
	_debuff_effects = active.duplicate()
	debuffs_changed.emit(_debuff_effects)


func debuff_effects() -> Array[DebuffEffect]:
	return _debuff_effects


func emit_died() -> void:
	died.emit()


func emit_inventory_reported(
	weapon_paths: PackedStringArray, passive_scene_paths: PackedStringArray, has_ability: bool
) -> void:
	inventory_reported.emit(weapon_paths, passive_scene_paths, has_ability)


func emit_run_restored(health: float, weapon_paths: PackedStringArray, passive_paths: PackedStringArray) -> void:
	run_restored.emit(health, weapon_paths, passive_paths)


func emit_joystick_moved(direction: Vector2) -> void:
	joystick_moved.emit(direction)
