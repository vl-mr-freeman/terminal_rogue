class_name ActorAbility extends Node

signal activated()
signal charge_changed(current: float, max_value: float)
signal phase_changed(active: bool, recharging: bool)
signal effect_changed(reward_id: String, icon: Texture2D)

const MAX_CHARGE := 1.0

@export var initial_effect: PackedScene

var is_active := false
var can_use := true
var charge := MAX_CHARGE
var recharging: bool:
	get:
		return not is_active and not can_use and _remaining > 0.0
var reward_id: String:
	get:
		return _effect.reward_id if _effect else ""
var icon: Texture2D:
	get:
		return _effect.icon if _effect else null
var effect_id: int:
	get:
		return _effect.get_instance_id() if _effect else -1

var _effect: ActiveEffect
var _remaining := 0.0
var _arena_transition := false
@onready var _health: ActorHealth = $"../ActorHealth"


func _ready() -> void:
	_health.died.connect(_on_died)
	GameEvents.battle_requested.connect(_on_battle_requested)
	GameEvents.room_generated.connect(_on_room_generated)
	equip_scene(initial_effect)


func equip_scene(scene: PackedScene, expected_id := "") -> bool:
	if not scene or not scene.can_instantiate() or _health.is_dead():
		return false
	var instance := scene.instantiate()
	var next := instance as ActiveEffect
	if not next or next.reward_id.is_empty() or not next.icon or next.reward_id == reward_id \
			or (not expected_id.is_empty() and next.reward_id != expected_id) \
			or next.duration <= 0.0 or next.cooldown <= 0.0:
		if instance:
			instance.free()
		return false
	_cancel()
	if _effect:
		_effect.free()
	_effect = next
	next.finish_requested.connect(_finish_action)
	add_child(next)
	can_use = true
	charge = MAX_CHARGE
	effect_changed.emit(reward_id, icon)
	charge_changed.emit(charge, MAX_CHARGE)
	phase_changed.emit(false, false)
	return true


func activate() -> bool:
	if not can_use or not _effect or _health.is_dead() or get_tree().paused:
		return false
	if _arena_transition and _effect is ActiveDash:
		return false
	if not _effect.try_start(get_parent() as ActorMovement):
		return false
	is_active = true
	can_use = false
	_remaining = _effect.duration
	phase_changed.emit(true, false)
	activated.emit()
	return true


## Единый отсчёт игрового времени после физического шага движения.
func _physics_process(delta: float) -> void:
	if can_use or not _effect or _health.is_dead():
		return
	_remaining = maxf(0.0, _remaining - delta)
	if _remaining < 0.000001:
		_remaining = 0.0
	if is_active:
		charge = _remaining / _effect.duration
		if _remaining == 0.0:
			_finish_action()
			return
	else:
		charge = MAX_CHARGE - _remaining / _effect.cooldown
		if _remaining == 0.0:
			can_use = true
			phase_changed.emit(false, false)
	charge_changed.emit(charge, MAX_CHARGE)


func _finish_action() -> void:
	if not is_active:
		return
	is_active = false
	_effect.finish()
	_remaining = _effect.cooldown
	charge = 0.0
	phase_changed.emit(false, true)
	charge_changed.emit(charge, MAX_CHARGE)


func _cancel() -> void:
	if is_active:
		is_active = false
		_effect.cancel()
	_remaining = 0.0


func _on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	_cancel()
	can_use = false
	phase_changed.emit(false, false)


func _on_battle_requested() -> void:
	_arena_transition = true
	if is_active and _effect is ActiveDash:
		_finish_action()


func _on_room_generated(_room_index: int, _center: Vector2, _spawn_points: Array[Vector2]) -> void:
	_arena_transition = false


func _exit_tree() -> void:
	GameEvents.battle_requested.disconnect(_on_battle_requested)
	GameEvents.room_generated.disconnect(_on_room_generated)
	_arena_transition = false
	_cancel()
