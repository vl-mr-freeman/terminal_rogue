@tool
class_name CurveRange extends Resource

enum Preset {
	CUSTOM,
	LINEAR,
	LOGARITHMIC,
	EXPONENTIAL,
	S_CURVE,
	S_CURVE_EARLY,
	S_CURVE_LATE,
	INVERSE_S_CURVE,
	BELL,
	INVERSE_BELL,
}

@export_group("Domain (X)")
@export var domain_min: float = 0.0:
	set(v):
		domain_min = v
		_sync_curves()

@export var domain_max: float = 1.0:
	set(v):
		domain_max = v
		_sync_curves()

@export_group("Value (Y)")
@export var min_value: float = 0.0
@export var max_value: float = 1.0

@export_group("Shape Presets")
@export var preset_min: Preset = Preset.LINEAR:
	set(v):
		preset_min = v
		_sync_curves()

@export var preset_max: Preset = Preset.LINEAR:
	set(v):
		preset_max = v
		_sync_curves()

@export_group("Curves")
@export var min_curve: Curve
@export var max_curve: Curve

var _applying: bool = false

func _init() -> void:
	_ensure_curves()
	_sync_curves()

func _ensure_curves() -> void:
	if min_curve == null:
		min_curve = _create_default_curve()
	if max_curve == null:
		max_curve = _create_default_curve()

func _create_default_curve() -> Curve:
	var c := Curve.new()
	c.min_value = 0.0
	c.max_value = 1.0
	c.min_domain = 0.0
	c.max_domain = 1.0
	var i0 := c.add_point(Vector2(0.0, 0.0))
	var i1 := c.add_point(Vector2(1.0, 1.0))
	# Используем правильные методы для Godot 4
	c.set_point_left_mode(i0, Curve.TANGENT_LINEAR)
	c.set_point_right_mode(i0, Curve.TANGENT_LINEAR)
	c.set_point_left_mode(i1, Curve.TANGENT_LINEAR)
	c.set_point_right_mode(i1, Curve.TANGENT_LINEAR)
	return c

func _sync_curves() -> void:
	if _applying:
		return
	_ensure_curves()
	_sync_one(min_curve, preset_min)
	_sync_one(max_curve, preset_max)

func _sync_one(curve: Curve, preset: Preset) -> void:
	if curve == null:
		return
	curve.min_domain = domain_min
	curve.max_domain = domain_max
	curve.min_value = 0.0
	curve.max_value = 1.0
	if preset != Preset.CUSTOM:
		_apply_preset_to(curve, preset)

func _apply_preset_to(curve: Curve, preset: Preset) -> void:
	if curve == null or preset == Preset.CUSTOM:
		return
	_applying = true
	curve.clear_points()

	var x0 := curve.min_domain
	var x1 := curve.max_domain
	if is_equal_approx(x0, x1):
		x1 = x0 + 1.0

	if preset == Preset.LINEAR:
		var i0 := curve.add_point(Vector2(x0, 0.0))
		var i1 := curve.add_point(Vector2(x1, 1.0))
		curve.set_point_left_mode(i0, Curve.TANGENT_LINEAR)
		curve.set_point_right_mode(i0, Curve.TANGENT_LINEAR)
		curve.set_point_left_mode(i1, Curve.TANGENT_LINEAR)
		curve.set_point_right_mode(i1, Curve.TANGENT_LINEAR)
	else:
		const SEGMENTS := 16
		for i in range(SEGMENTS + 1):
			var t := float(i) / float(SEGMENTS)
			var x : float = lerp(x0, x1, t)
			var y := _shape_value(preset, t)
			var idx := curve.add_point(Vector2(x, clampf(y, 0.0, 1.0)))
			curve.set_point_left_mode(idx, Curve.TANGENT_LINEAR)
			curve.set_point_right_mode(idx, Curve.TANGENT_LINEAR)
	_applying = false

func _shape_value(preset: Preset, t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	match preset:
		Preset.LINEAR:
			return t
		Preset.LOGARITHMIC:
			return log(1.0 + 15.0 * t) / log(16.0)
		Preset.EXPONENTIAL:
			return (exp(4.0 * t) - 1.0) / (exp(4.0) - 1.0)
		Preset.S_CURVE:
			return t * t * (3.0 - 2.0 * t)
		Preset.S_CURVE_EARLY:
			var u := pow(t, 0.6)
			return u * u * (3.0 - 2.0 * u)
		Preset.S_CURVE_LATE:
			var u := pow(t, 1.6)
			return u * u * (3.0 - 2.0 * u)
		Preset.INVERSE_S_CURVE:
			if t < 0.5:
				return 0.5 * (1.0 - pow(1.0 - 2.0 * t, 2.0))
			return 0.5 + 0.5 * pow(2.0 * t - 1.0, 2.0)
		Preset.BELL:
			return pow(sin(PI * t), 2.0)
		Preset.INVERSE_BELL:
			return 1.0 - pow(sin(PI * t), 2.0)
	return t

func sample(x: float) -> float:
	_ensure_curves()
	var mn := min_curve.sample(x) if min_curve else 0.0
	var mx := max_curve.sample(x) if max_curve else 0.0
	var v_min : float = lerp(min_value, max_value, mn)
	var v_max : float = lerp(min_value, max_value, mx)
	if v_max < v_min:
		v_max = v_min
	return randf_range(v_min, v_max)

func sample_int(x: float) -> int:
	_ensure_curves()
	var mn := min_curve.sample(x) if min_curve else 0.0
	var mx := max_curve.sample(x) if max_curve else 0.0
	var v_min := roundi(lerp(min_value, max_value, mn))
	var v_max := roundi(lerp(min_value, max_value, mx))
	if v_max < v_min:
		v_max = v_min
	return randi_range(v_min, v_max)
