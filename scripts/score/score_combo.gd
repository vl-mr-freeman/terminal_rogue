class_name ScoreCombo
extends Node

@export_group("Multiplier")
@export var multiplier_curve: Curve
@export_group("Timing")
@export_range(0.5, 30.0, 0.1) var hold_time := 3.0
@export_range(0.01, 1.0, 0.01) var combo_step := 0.25
@export_range(0.0, 1.0, 0.01) var lazy_step_ratio := 0.5

var _progress := 0.0
var _idle_time := 0.0
var _started := false


func _ready() -> void:
        PlayerScore.award_received.connect(_on_award_received)
        GameEvents.world_evaporated.connect(_on_world_evaporated)


func _process(delta: float) -> void:
        if not _started:
                return
        _idle_time += delta
        if _idle_time >= hold_time:
                _expire()


func _on_award_received(_reason: int, _amount: int) -> void:
        var quickness := lazy_step_ratio
        if _started:
                quickness = 1.0 - clampf(_idle_time / maxf(hold_time, 0.01), 0.0, 1.0)
        _started = true
        _idle_time = 0.0
        _progress = minf(_progress + combo_step * lerpf(lazy_step_ratio, 1.0, quickness), 1.0)
        PlayerScore.multiplier = _sample_multiplier()


func _expire() -> void:
        _started = false
        _progress = 0.0
        _idle_time = 0.0
        PlayerScore.multiplier = 1.0
        PlayerScore.commit_pending()


func _on_world_evaporated() -> void:
        _started = false
        _progress = 0.0
        _idle_time = 0.0


func _sample_multiplier() -> float:
        if multiplier_curve == null:
                return 1.0 + 2.0 * _progress
        return multiplier_curve.sample(_progress)
