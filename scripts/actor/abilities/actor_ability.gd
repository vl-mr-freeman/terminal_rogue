class_name ActorAbility extends Node

signal activated()

signal charge_changed(current: float, max_value: float)

signal phase_changed(active: bool, recharging: bool)

const MAX_CHARGE := 1.0

@export_range(0.1, 30.0, 0.1) var duration := 5.0
@export_range(0.1, 60.0, 0.1) var cooldown := 10.0

var is_active := false
var can_use := true
var charge: float:
	get:
		return _charge
var recharging: bool:
	get:
		return not is_active and not can_use

@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _health: ActorHealth = $"../ActorHealth"

var _duration_timer: Timer
var _cooldown_timer: Timer
var _temporary_weapon: Weapon
var _charge := MAX_CHARGE


func _ready() -> void:
	assert(_equipment != null, "ActorAbility requires an ActorEquipment sibling node")
	assert(_health != null, "ActorAbility requires an ActorHealth sibling node")
	_health.died.connect(_on_died)
	_duration_timer = Timer.new()
	_duration_timer.one_shot = true
	_duration_timer.timeout.connect(_on_duration_ended)
	add_child(_duration_timer)
	_cooldown_timer = Timer.new()
	_cooldown_timer.one_shot = true
	_cooldown_timer.timeout.connect(_on_cooldown_ended)
	add_child(_cooldown_timer)


func _exit_tree() -> void:
	_remove_temporary_weapon()


func _process(_delta: float) -> void:
	var previous := _charge
	if is_active:
		_charge = clampf(_duration_timer.time_left / maxf(duration, 0.001), 0.0, MAX_CHARGE)
	elif not can_use:
		_charge = MAX_CHARGE - clampf(_cooldown_timer.time_left / maxf(cooldown, 0.001), 0.0, MAX_CHARGE)
	if not is_equal_approx(previous, _charge):
		charge_changed.emit(_charge, MAX_CHARGE)


func activate() -> bool:
	if _equipment == null or is_active or not can_use or _equipment.weapon_count < 1:
		return false
	if _equipment.weapon_count == 1 and not _create_temporary_weapon():
		return false
	is_active = true
	can_use = false
	phase_changed.emit(is_active, recharging)
	activated.emit()
	_equipment.dual_fire = true
	_duration_timer.start(duration)
	return true


func refill() -> void:
	_cooldown_timer.stop()
	can_use = true
	_charge = MAX_CHARGE
	charge_changed.emit(_charge, MAX_CHARGE)
	phase_changed.emit(is_active, recharging)


func _on_duration_ended() -> void:
	_end_ability()


func _on_cooldown_ended() -> void:
	can_use = true
	_charge = MAX_CHARGE
	charge_changed.emit(_charge, MAX_CHARGE)
	phase_changed.emit(is_active, recharging)


func _on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	if is_active:
		_end_ability()


func _end_ability() -> void:
	if _equipment:
		_equipment.dual_fire = false
	_remove_temporary_weapon()
	is_active = false
	_duration_timer.stop()
	_cooldown_timer.start(cooldown)
	phase_changed.emit(is_active, recharging)


func _create_temporary_weapon() -> bool:
	var weapons := _equipment.weapons
	if weapons.is_empty():
		return false
	var original: Weapon = weapons.back()
	if not is_instance_valid(original) or original.scene_file_path.is_empty():
		return false
	var packed_weapon := load(original.scene_file_path) as PackedScene
	if packed_weapon == null:
		return false
	_temporary_weapon = packed_weapon.instantiate() as Weapon
	if _temporary_weapon == null:
		return false
	get_tree().current_scene.add_child(_temporary_weapon)
	_equipment.temporary_weapon = _temporary_weapon
	return true


func _remove_temporary_weapon() -> void:
	if is_instance_valid(_equipment):
		_equipment.temporary_weapon = null
	elif is_instance_valid(_temporary_weapon):
		_temporary_weapon.queue_free()
	_temporary_weapon = null
