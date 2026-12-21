class_name PassiveSlot extends Node

signal effects_changed(effects: Array[PassiveEffect])

signal shield_restored

const CHANNEL_SPEED := &"speed"
const CHANNEL_WEAPON_SPEED := &"weapon_speed"
const CHANNEL_OUTGOING := &"outgoing"
const CHANNEL_INCOMING := &"incoming"

var _effects: Array[PassiveEffect] = []
var _channel_values: Dictionary = {}

@onready var _actor_health: ActorHealth = $"../ActorHealth"
@onready var _actor_ability: ActorAbility = $"../ActorAbility"
@onready var _actor_movement: ActorMovement = $".."
@onready var _actor_equipment: ActorEquipment = $"../ActorEquipment"


func _ready() -> void:
	for child in get_children():
		if child is PassiveEffect:
			_equip(child as PassiveEffect)
	_actor_equipment.weapons_changed.connect(_on_weapons_changed)
	effects_changed.emit(_effects.duplicate())


func effects() -> Array[PassiveEffect]:
	return _effects.duplicate()


func effect_for_entry(entry: TerminalLootEntry) -> PassiveEffect:
	if entry == null or entry.passive_scene == null:
		return null
	var path := entry.passive_scene.resource_path
	for effect in _effects:
		if is_instance_valid(effect) and effect.scene_file_path == path:
			return effect
	return null


func equip_scene(effect_scene: PackedScene, replaced: PassiveEffect = null) -> bool:
	if effect_scene == null:
		return false
	var effect := effect_scene.instantiate() as PassiveEffect
	if effect == null:
		return false
	var index := _effects.size()
	if replaced != null and _effects.has(replaced):
		index = _effects.find(replaced)
		_remove_effect(replaced)
	add_child(effect)
	_effects.insert(mini(index, _effects.size()), effect)
	_equip(effect)
	effects_changed.emit(_effects.duplicate())
	return true


func _equip(effect: PassiveEffect) -> void:
	effect.speed_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_SPEED))
	effect.weapon_speed_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_WEAPON_SPEED))
	effect.outgoing_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_OUTGOING))
	effect.incoming_multiplier_changed.connect(_on_multiplier_changed.bind(effect, CHANNEL_INCOMING))
	effect.heal_requested.connect(_on_heal_requested)
	effect.shield_restored.connect(shield_restored.emit)
	effect.setup(_actor_health, _actor_ability)


func _remove_effect(effect: PassiveEffect) -> void:
	var index := _effects.find(effect)
	if index < 0:
		return
	var values: Variant = _channel_values.get(effect.get_instance_id())
	_channel_values.erase(effect.get_instance_id())
	_effects.remove_at(index)
	if effect.get_parent() == self:
		effect.queue_free()
	if values is Dictionary:
		for channel in (values as Dictionary).keys():
			_apply_channel(channel)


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
