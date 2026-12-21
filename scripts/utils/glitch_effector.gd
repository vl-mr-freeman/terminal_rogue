class_name GlitchEffector
extends Node2D

@export_group("Baseline")
@export_range(0.0, 1.0, 0.01) var rest_intensity_max := 0.5
@export_range(0.0, 1.0, 0.01) var rest_intensity_min := 0.0
@export_group("Spike")
@export_range(0.0, 2.0, 0.01) var spike_gain := 1.0
@export_range(0.0, 2.0, 0.01) var spike_limit := 1.0
@export_range(0.1, 10.0, 0.1) var spike_decay_speed := 2.5
@export_group("Motion")
@export_range(0.5, 30.0, 0.1) var rise_speed := 8.0
@export_range(0.1, 10.0, 0.1) var settle_speed := 1.5
@export_group("Materialize")
@export var hide_on_disappear := false

var baseline_ratio: float:
	get:
		return _baseline
	set(value):
		_baseline = lerpf(rest_intensity_max, rest_intensity_min, clampf(value, 0.0, 1.0))

var _mat: ShaderMaterial
var _baseline := 0.0
var _spike := 0.0
var _current := 0.0
var _materialize_tween: Tween
@onready var _health: ActorHealth = get_node("../ActorHealth")


func _ready() -> void:
	if material is ShaderMaterial:
		_mat = material.duplicate()
		material = _mat
	_health.health_changed.connect(_on_health_changed)
	_health.damaged.connect(_on_damaged)
	_health.healed.connect(_on_healed)
	_current = _baseline
	_apply_intensity()


func spike(strength: float = 1.0) -> void:
	_spike = minf(spike_limit, _spike + maxf(strength, 0.0) * spike_gain)


func appear(duration: float = 1.0) -> Tween:
	_kill_materialize_tween()
	visible = true
	_materialize_tween = create_tween()
	_materialize_tween.tween_method(_set_materialize, 0.0, 1.0, duration).set_ease(Tween.EASE_OUT).set_trans(
		Tween.TRANS_QUAD
	)
	return _materialize_tween


func disappear(duration: float = 1.0) -> Tween:
	_kill_materialize_tween()
	_materialize_tween = create_tween()
	_materialize_tween.tween_method(_set_materialize, 1.0, 0.0, duration).set_ease(Tween.EASE_OUT).set_trans(
		Tween.TRANS_QUAD
	)
	if hide_on_disappear:
		_materialize_tween.tween_callback(hide)
	return _materialize_tween


func show_and_appear(duration: float = 1.0) -> Tween:
	return appear(duration)


func _on_health_changed(current: float, max_value: float) -> void:
	baseline_ratio = current / maxf(max_value, 0.001)


func _on_damaged(amount: float, _protection_absorbed: float) -> void:
	spike(amount / _reference_max())


func _on_healed(health_amount: float, _protection_amount: float) -> void:
	spike(health_amount / _reference_max())


func _process(delta: float) -> void:
	var rate := ActiveSlowTime.actor_rate(get_parent())
	delta *= rate
	if _materialize_tween and _materialize_tween.is_valid():
		_materialize_tween.set_speed_scale(rate)
	if _spike > 0.0:
		_spike = maxf(0.0, _spike - spike_decay_speed * delta)
	var target := minf(_baseline + _spike, 1.0)
	var speed := rise_speed if target > _current else settle_speed
	_current = move_toward(_current, target, speed * delta)
	_apply_intensity()


func _apply_intensity() -> void:
	if _mat:
		_mat.set_shader_parameter("glitch_intensity", _current)


func _set_materialize(value: float) -> void:
	if _mat:
		_mat.set_shader_parameter("materialize", value)


func _kill_materialize_tween() -> void:
	if _materialize_tween and _materialize_tween.is_valid():
		_materialize_tween.kill()


func _reference_max() -> float:
	return maxf(_health.health_max, 0.001)
