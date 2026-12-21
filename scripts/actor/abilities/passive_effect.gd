class_name PassiveEffect extends Node

signal speed_multiplier_changed(multiplier: float)

## Множитель скорости оружия (темп стрельбы и перезарядка).
## Приходит в PassiveSlot и применяется ко всему активному оружию (CHANNEL_WEAPON_SPEED).
signal weapon_speed_multiplier_changed(multiplier: float)

signal outgoing_multiplier_changed(multiplier: float)

signal incoming_multiplier_changed(multiplier: float)

signal heal_requested(health_amount: float, protection_amount: float)

signal shield_restored
signal readiness_changed(active: bool)

@export var icon: Texture2D

@export var ui_icon: Texture2D
var _health: ActorHealth


func setup(health: ActorHealth) -> void:
	assert(health != null, "PassiveEffect requires an ActorHealth component")
	_health = health
	_bind()


func _bind() -> void:
	pass


func display_icon() -> Texture2D:
	return ui_icon if ui_icon != null else icon
