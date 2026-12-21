class_name PassiveSlot extends Node

signal shield_restored

signal effect_changed(icon: Texture2D, active: bool)

var effect_id: int:
	get:
		return _effect.get_instance_id() if _effect else 0

var effect_icon: Texture2D:
	get:
		return _effect.icon if _effect else null

var effect_scene_path: String:
	get:
		return _effect.scene_file_path if _effect else ""

var _effect: PassiveEffect

@onready var _actor_health: ActorHealth = $"../ActorHealth"
@onready var _actor_movement: ActorMovement = $".."


@onready var _equipment: ActorEquipment = $"../ActorEquipment"
var _boosted: Array[Weapon] = []
var _speed := 1.0


func _ready() -> void:
	_equipment.weapons_changed.connect(_sync_weapons)
	_actor_health.died.connect(_on_died)
	for child in get_children():
		if child is PassiveEffect:
			_equip(child as PassiveEffect)
			break


func equip_scene(effect_scene: PackedScene) -> bool:
	if effect_scene == null or _actor_health.is_dead():
		return false
	var instance := effect_scene.instantiate()
	var effect := instance as PassiveEffect
	if effect == null:
		if instance:
			instance.free()
		return false
	clear_effect()
	add_child(effect)
	_equip(effect)
	return true


func _equip(effect: PassiveEffect) -> void:
	_effect = effect
	effect.speed_multiplier_changed.connect(_on_speed_multiplier_changed)
	effect.outgoing_multiplier_changed.connect(_on_outgoing_multiplier_changed)
	effect.incoming_multiplier_changed.connect(_on_incoming_multiplier_changed)
	effect.heal_requested.connect(_on_heal_requested)
	effect.shield_restored.connect(shield_restored.emit)
	effect.readiness_changed.connect(_on_readiness_changed)
	effect.setup(_actor_health)
	effect_changed.emit(effect.icon, true)


func clear_effect() -> void:
	if _effect == null:
		return
	_on_speed_multiplier_changed(1.0)
	_on_outgoing_multiplier_changed(1.0)
	_on_incoming_multiplier_changed(1.0)
	_effect.free()
	_effect = null
	effect_changed.emit(null, false)


func _on_speed_multiplier_changed(multiplier: float) -> void:
	_actor_movement.speed_multiplier = multiplier
	_speed = multiplier
	_sync_weapons(_equipment.current_weapons)


func _sync_weapons(active: Array[Weapon]) -> void:
	for weapon in _boosted:
		if is_instance_valid(weapon) and not active.has(weapon):
			weapon.set_speed_multiplier(1.0)
	_boosted.clear()
	for weapon in active:
		weapon.set_speed_multiplier(_speed)
		if _speed != 1.0:
			_boosted.append(weapon)


func _on_readiness_changed(active: bool) -> void:
	effect_changed.emit(_effect.icon, active)


func _on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	clear_effect()


func _on_outgoing_multiplier_changed(multiplier: float) -> void:
	_actor_health.set_outgoing_multiplier(multiplier)


func _on_incoming_multiplier_changed(multiplier: float) -> void:
	_actor_health.set_incoming_multiplier(multiplier)


func _on_heal_requested(health_amount: float, protection_amount: float) -> void:
	_actor_health.heal(health_amount, protection_amount)
