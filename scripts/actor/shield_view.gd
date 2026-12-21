class_name ShieldView
extends GlitchEffector

@export var break_sound: AudioStream
@export_range(0.5, 1.5, 0.01) var break_pitch_min := 0.95
@export_range(0.5, 1.5, 0.01) var break_pitch_max := 1.05

var _protection_previous := 0.0


func _ready() -> void:
	super()
	_health.protection_changed.connect(_on_protection_changed)
	var slot := get_node_or_null("../PassiveSlot") as PassiveSlot
	if slot:
		slot.shield_restored.connect(_on_shield_restored)
	_protection_previous = _health.protection
	baseline_ratio = _health.protection / maxf(_health.protection_max, 0.001)
	if not _health.is_protected():
		hide()


func _on_health_changed(_current: float, _max_value: float) -> void:
	pass


func _on_healed(_health_amount: float, protection_amount: float) -> void:
	spike(protection_amount / _reference_max())


func _on_protection_changed(current: float, max_value: float) -> void:
	baseline_ratio = current / maxf(max_value, 0.001)
	if current > 0.0 and _protection_previous <= 0.0:
		show_and_appear()
	elif current <= 0.0 and _protection_previous > 0.0:
		disappear()
		if break_sound:
			Sfx.play_at(break_sound, global_position, Vector2(break_pitch_min, break_pitch_max))
	_protection_previous = current


func _on_shield_restored() -> void:
	show_and_appear()


func _reference_max() -> float:
	return maxf(_health.protection_max, 0.001)
