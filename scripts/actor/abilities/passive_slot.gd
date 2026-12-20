class_name PassiveSlot extends Node

signal shield_restored

signal effect_changed(icon: Texture2D, active: bool)

var effect_icon: Texture2D:
	get:
		return _effect.icon if _effect else null

var effect_scene_path: String:
	get:
		return _effect.scene_file_path if _effect else ""

var _effect: PassiveEffect

@onready var _actor_health: ActorHealth = $"../ActorHealth"
@onready var _actor_ability: ActorAbility = $"../ActorAbility"
@onready var _actor_movement: ActorMovement = $".."


func _ready() -> void:
	for child in get_children():
		if child is PassiveEffect:
			_equip(child as PassiveEffect)
			break


func equip_scene(effect_scene: PackedScene) -> bool:
	if effect_scene == null:
		return false
	var effect := effect_scene.instantiate() as PassiveEffect
	if effect == null:
		return false
	_drop_effect()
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
	effect.setup(_actor_health, _actor_ability)
	effect_changed.emit(effect.icon, true)


func _drop_effect() -> void:
	if _effect == null:
		return
	_on_speed_multiplier_changed(1.0)
	_on_outgoing_multiplier_changed(1.0)
	_on_incoming_multiplier_changed(1.0)
	_effect.queue_free()
	_effect = null


func _on_speed_multiplier_changed(multiplier: float) -> void:
	_actor_movement.speed_multiplier = multiplier


func _on_outgoing_multiplier_changed(multiplier: float) -> void:
	_actor_health.outgoing_multiplier = multiplier


func _on_incoming_multiplier_changed(multiplier: float) -> void:
	_actor_health.incoming_multiplier = multiplier


func _on_heal_requested(health_amount: float, protection_amount: float) -> void:
	_actor_health.heal(health_amount, protection_amount)
