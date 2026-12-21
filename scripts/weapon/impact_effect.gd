class_name ImpactEffect extends Node2D

@export_range(0.05, 2.0, 0.05) var lifetime := 0.25
@export_range(0.5, 4.0, 0.05) var start_scale := 0.5
@export_range(0.5, 6.0, 0.05) var end_scale := 1.8
@export_range(0.0, 360.0, 1.0) var max_spin := 90.0
@export_range(0.0, 90.0, 1.0) var drift_max := 6.0

var _drift := Vector2.ZERO

func _ready() -> void:
        rotation = randf_range(0.0, TAU)
        scale = Vector2.ONE * start_scale
        _drift = Vector2.RIGHT.rotated(randf_range(0.0, TAU)) * randf_range(0.0, drift_max)
        var tween := create_tween().set_parallel(true)
        tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
        tween.tween_property(self, "scale", Vector2.ONE * end_scale, lifetime)
        tween.tween_property(self, "modulate:a", 0.0, lifetime)
        tween.tween_property(self, "rotation", rotation + deg_to_rad(max_spin), lifetime)
        tween.set_parallel(false)
        tween.tween_callback(queue_free)

func _process(delta: float) -> void:
        position += _drift * delta
