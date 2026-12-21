extends Node


func vibrate(duration_ms: float, amplitude := 1.0) -> void:
	var strength := Settings.vibration_strength
	if strength <= 0.0:
		return
	Input.vibrate_handheld(int(duration_ms * strength), clampf(amplitude * strength, 0.0, 1.0))
