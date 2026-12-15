class_name ActorEffector
extends Node2D

@export var effectable: Node2D
@export var min_glitch_intensity: float = 0.0
@export var max_glitch_intensity: float = 0.5
@export var peak_glitch_intensity: float = 1.0

@export var rise_time: float = 0.1

var _mat: ShaderMaterial
var _current := 0.0
var _last_ratio := 1.0
var _tween: Tween


func _ready() -> void:
	_mat = (effectable.material as ShaderMaterial).duplicate()
	effectable.material = _mat
	_set_shader_glitch_intensity(min_glitch_intensity)

func glitch(health_ratio: float, duration: float = 1.0) -> void:
	health_ratio = clampf(health_ratio, 0.0, 1.0)
	var rest := _rest_intensity(health_ratio)
	var damaged := health_ratio < _last_ratio
	_last_ratio = health_ratio

	_kill_tween()
	_tween = create_tween()
	if damaged:
		var peak := maxf(peak_glitch_intensity, rest)
		_tween.tween_method(_set_shader_glitch_intensity, _current, peak, rise_time) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_tween.tween_method(_set_shader_glitch_intensity, peak, rest, duration) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	else:
		_tween.tween_method(_set_shader_glitch_intensity, _current, rest, duration)

func appear(duration: float = 1.0) -> Tween:
	_kill_tween()
	var tween = create_tween()
	tween.tween_method(_set_shader_materialize, 0.0, 1.0, duration) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return tween

func disappear(duration: float = 1.0) -> Tween:
	_kill_tween()
	var tween = create_tween()
	tween.tween_method(_set_shader_materialize, 1.0, 0.0, duration) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return tween

func set_immediate(health_ratio: float) -> void:
	health_ratio = clampf(health_ratio, 0.0, 1.0)
	_last_ratio = health_ratio
	_kill_tween()
	_set_shader_glitch_intensity(_rest_intensity(health_ratio))

func _rest_intensity(health_ratio: float) -> float:
	return lerpf(max_glitch_intensity, min_glitch_intensity, health_ratio)

func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()

func _set_shader_glitch_intensity(intensity: float) -> void:
	_current = intensity
	_mat.set_shader_parameter("glitch_intensity", intensity)

func _set_shader_materialize(value: float) -> void:
	_mat.set_shader_parameter("materialize", value)

func _on_actor_health_after_health_change(previous: float, current: float, max: float) -> void:
	set_immediate(current / max)


func _on_actor_health_after_protection_change(previous: float, current: float, max: float) -> void:
	set_immediate(current / max)
