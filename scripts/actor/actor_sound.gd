class_name ActorSound
extends Node2D

@export_group("Streams")
@export var spawn_sound: AudioStream
@export var death_sound: AudioStream
@export var hurt_shield_sound: AudioStream
@export var hurt_health_sound: AudioStream
@export var heal_sound: AudioStream
@export var ability_sound: AudioStream
@export_group("Feedback")
@export var vibrate_on_damage := false
@export var hurt_pitch := Vector2(0.9, 1.1)
@export var fx_pitch := Vector2(0.75, 1.25)


func _ready() -> void:
	if spawn_sound:
		Sfx.play_at(spawn_sound, global_position, Vector2(0.95, 1.05))


func on_damaged(amount: float, protection_absorbed: float) -> void:
	if amount - protection_absorbed > 0.001 and hurt_health_sound:
		Sfx.play_at(hurt_health_sound, global_position, hurt_pitch)
	elif protection_absorbed > 0.0 and hurt_shield_sound:
		Sfx.play_at(hurt_shield_sound, global_position, hurt_pitch)
	if vibrate_on_damage:
		Haptics.vibrate(amount * 100.0, amount / 2.0)


func on_healed(_health_amount: float, _protection_amount: float) -> void:
	if heal_sound:
		Sfx.play_at(heal_sound, global_position, fx_pitch)


func on_ability_activated() -> void:
	if ability_sound:
		Sfx.play_at(ability_sound, global_position, fx_pitch)


func on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	if death_sound:
		Sfx.play_at(death_sound, global_position, fx_pitch)
