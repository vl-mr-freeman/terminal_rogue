class_name PassiveSlot extends Node

signal effects_changed(effects: Array[PassiveEffect])

signal shield_restored

const CHANNEL_SPEED := &"speed"
const CHANNEL_WEAPON_SPEED := &"weapon_speed"
const CHANNEL_OUTGOING := &"outgoing"
const CHANNEL_INCOMING := &"incoming"

const LIMIT := 2
var _effects: Array[PassiveEffect] = [null, null]
var _cooling: Array[PassiveEffect] = []
var _channel_values: Dictionary = {}

@onready var _actor_health: ActorHealth = $"../ActorHealth"
@onready var _actor_movement: ActorMovement = $".."
@onready var _actor_equipment: ActorEquipment = $"../ActorEquipment"




func _ready() -> void:
	for child in get_children():
		if child is PassiveEffect:
			_equip(child as PassiveEffect)
	_actor_equipment.weapons_changed.connect(_on_weapons_changed)
	_actor_health.died.connect(_on_died)
	effects_changed.emit(effects())


func effects() -> Array[PassiveEffect]:
	var result: Array[PassiveEffect] = []
	for effect in _effects:
		if effect:
			result.append(effect)
	return result


func effect_at(index: int) -> PassiveEffect:
	return _effects[index] if index >= 0 and index < LIMIT else null


func effect_id(index: int) -> int:
	if index < 0 or index >= LIMIT:
		return -1
	return _effects[index].get_instance_id() if _effects[index] else 0


func is_charged(effect: PassiveEffect) -> bool:
	return not _cooling.has(effect)


func _find(path: String) -> PassiveEffect:
	for effect in effects():
		if effect.scene_file_path == path:
			return effect
	return null


func _create(scene: PackedScene) -> PassiveEffect:
	if not scene or not scene.can_instantiate():
		return null
	var instance := scene.instantiate()
	if instance is PassiveEffect:
		return instance
	if instance:
		instance.free()
	return null


func equip_scene(scene: PackedScene, index: int, expected_id: int) -> bool:
	if _actor_health.is_dead() or expected_id < 0 or effect_id(index) != expected_id:
		return false
	if not scene or scene.resource_path.is_empty() or _find(scene.resource_path):
		return false
	var effect := _create(scene)
	if not effect:
		return false
	_remove_effect(_effects[index])
	_effects[index] = effect
	_equip(effect)
	effects_changed.emit(effects())
	return true


func restore(paths: PackedStringArray) -> void:
	if _actor_health.is_dead():
		return
	var next: Array[PassiveEffect] = []
	for path in paths:
		if not path.begins_with("res://scenes/actor/abilities/passives/") or not path.ends_with(".tscn") or ".." in path:
			continue
		if not ResourceLoader.exists(path, "PackedScene"):
			continue
		var scene := load(path) as PackedScene
		if not scene or next.any(func(item: PassiveEffect): return item.scene_file_path == scene.resource_path):
			continue
		var effect := _find(scene.resource_path)
		if not effect:
			effect = _create(scene)
		if effect:
			next.append(effect)
		if next.size() == LIMIT:
			break
	if next == effects():
		return
	for effect in effects():
		if not next.has(effect):
			_remove_effect(effect)
	next.resize(LIMIT)
	_effects = next
	for effect in effects():
		if not effect.get_parent():
			_equip(effect)
	effects_changed.emit(effects())


func _equip(effect: PassiveEffect) -> void:
	add_child(effect)
	effect.readiness_changed.connect(_on_readiness_changed.bind(effect))
	effect.speed_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_SPEED))
	effect.weapon_speed_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_WEAPON_SPEED))
	effect.outgoing_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_OUTGOING))
	effect.incoming_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_INCOMING))
	effect.heal_requested.connect(_on_heal_requested)
	effect.shield_restored.connect(shield_restored.emit)
	effect.setup(_actor_health)


func _on_readiness_changed(active: bool, effect: PassiveEffect) -> void:
	if active:
		_cooling.erase(effect)
	elif not _cooling.has(effect):
		_cooling.append(effect)
	effects_changed.emit(effects())


func _remove_effect(effect: PassiveEffect) -> void:
	if not effect:
		return
	_cooling.erase(effect)
	var values: Dictionary = _channel_values.get(effect.get_instance_id(), {})
	_channel_values.erase(effect.get_instance_id())
	_effects[_effects.find(effect)] = null
	effect.free()
	for channel in values:
		_apply_channel(channel)


func _on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	for effect in effects():
		_remove_effect(effect)
	effects_changed.emit(effects())




func _on_multiplier_changed(value: float, effect: PassiveEffect, channel: StringName) -> void:
	if not _effects.has(effect):
		return
	var stored: Variant = _channel_values.get(effect.get_instance_id())
	var values: Dictionary = stored if stored is Dictionary else {}
	values[channel] = value
	_channel_values[effect.get_instance_id()] = values
	_apply_channel(channel)


func _apply_channel(channel: StringName) -> void:
	var product := 1.0
	for values in _channel_values.values():
		product *= float((values as Dictionary).get(channel, 1.0))
	match channel:
		CHANNEL_SPEED:
			_actor_movement.speed_multiplier = product
		CHANNEL_WEAPON_SPEED:
			_apply_weapon_speed(product)
		CHANNEL_OUTGOING:
			_actor_health.set_outgoing_multiplier(product)
		CHANNEL_INCOMING:
			_actor_health.set_incoming_multiplier(product)


func _on_weapons_changed(_active_weapons: Array[Weapon]) -> void:
	# Новое подобранное оружие тоже должно стрелять и перезаряжаться с учётом пассивок.
	_apply_channel(CHANNEL_WEAPON_SPEED)


func _apply_weapon_speed(multiplier: float) -> void:
	for weapon in _actor_equipment.current_weapons:
		if is_instance_valid(weapon):
			weapon.set_speed_multiplier(multiplier)


func _on_heal_requested(health_amount: float, protection_amount: float) -> void:
	_actor_health.heal(health_amount, protection_amount)
