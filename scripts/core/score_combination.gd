class_name ScoreCombo extends Resource

@export_group("Multiplier")
@export var multiplier_curve: Curve:
        set(value):
                multiplier_curve = value
                if multiplier_curve == null:
                        _apply_default_curve()
@export_range(1.0, 10.0, 0.1) var multiplier_min := 1.0
@export_range(1.0, 10.0, 0.1) var multiplier_max := 3.0
@export_group("Combo")
@export_range(0.1, 10.0, 0.1) var combo_window := 2.5
@export_range(0.0, 1.0, 0.01) var heat_per_hit := 0.1
@export_range(0.0, 1.0, 0.01) var heat_decay := 0.12
@export_range(0.1, 10.0, 0.05) var merge_delay := 1.25

var heat := 0.0

func _init() -> void:
        if multiplier_curve == null:
                _apply_default_curve()

func register_hit() -> float:
        heat = minf(heat + heat_per_hit, 1.0)
        return current_multiplier()

func tick(delta: float) -> void:
        heat = maxf(heat - heat_decay * delta, 0.0)

func current_multiplier() -> float:
        var t := clampf(heat, 0.0, 1.0)
        var shaped := multiplier_curve.sample_baked(t) if multiplier_curve else t
        return lerpf(multiplier_min, multiplier_max, clampf(shaped, 0.0, 1.0))

func reset() -> void:
        heat = 0.0

func _apply_default_curve() -> void:
        var curve := Curve.new()
        curve.min_value = 0.0
        curve.max_value = 1.0
        curve.min_domain = 0.0
        curve.max_domain = 1.0
        var segments := 8
        for i in range(segments + 1):
                var t := float(i) / float(segments)
                var y := t * t * (3.0 - 2.0 * t)
                var index := curve.add_point(Vector2(t, y))
                curve.set_point_left_mode(index, Curve.TANGENT_LINEAR)
                curve.set_point_right_mode(index, Curve.TANGENT_LINEAR)
        multiplier_curve = curve
