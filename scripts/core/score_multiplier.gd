class_name ScoreMultiplier
extends RefCounted

const CURVE_PATH := "res://assets/curves/score_multiplier.tres"

@export var curve: Curve = load(CURVE_PATH)
@export_range(1.0, 10.0, 0.1) var max_multiplier := 3.0
@export_range(0.5, 30.0, 0.5) var window_seconds := 6.0
@export_range(1, 64, 1) var window_capacity := 8

var _gain_times: Array[float] = []

func notify_gain(now: float) -> void:
	_prune(now)
	_gain_times.append(now)

func value_at(now: float) -> float:
	_prune(now)
	var intensity := clampf(float(_gain_times.size()) / float(window_capacity), 0.0, 1.0)
	var shaped := curve.sample(intensity) if curve != null else intensity
	return 1.0 + shaped * (max_multiplier - 1.0)

func value_at_after_gain(now: float) -> float:
	notify_gain(now)
	return value_at(now)

func clear() -> void:
	_gain_times.clear()

func _prune(now: float) -> void:
	while not _gain_times.is_empty() and now - _gain_times[0] > window_seconds:
		_gain_times.remove_at(0)
