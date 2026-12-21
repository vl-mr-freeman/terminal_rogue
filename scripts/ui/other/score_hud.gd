class_name ScoreHud
extends Control

const GLITCH_BASELINE := 0.1
const GLITCH_SPIKE := 0.6
const GLITCH_DECAY_SPEED := 0.8
const MATERIALIZE_SPEED := 3.0
const PULSE_PEAK := 1.35
const PULSE_DURATION := 0.4
const MERGE_DURATION := 0.9
const GAP := 6.0
const BADGE_LIFT := 3.0

@onready var _score_label: Label = $"Label (Score)"
@onready var _added_label: Label = $"Label (Added Score)"
@onready var _multiplier_label: Label = $"Label (Multiplier)"

var _displayed_score := 0.0
var _merge_tween: Tween
var _pulse_tweens := {}
var _materialize := {}
var _spikes := {}
var _transitioning := false


var _multiplier := 1.0


func _ready() -> void:
        _multiplier = PlayerScore.combo.current_multiplier()
        _displayed_score = float(PlayerScore.current)
        _score_label.text = _format_score(PlayerScore.current)
        _added_label.text = _format_added(PlayerScore.pending)
        _multiplier_label.text = _format_multiplier(_multiplier)
        _materialize[_score_label] = 1.0
        _materialize[_added_label] = 1.0 if PlayerScore.pending > 0 else 0.0
        _materialize[_multiplier_label] = 1.0 if PlayerScore.pending > 0 else 0.0
        PlayerScore.score_changed.connect(_on_score_changed)
        PlayerScore.added_updated.connect(_on_added_updated)
        PlayerScore.score_awarded.connect(_on_score_awarded)
        PlayerScore.added_merged.connect(_on_added_merged)
        var screen := _find_screen()
        if screen != null:
                screen.show_started.connect(_on_screen_transition_started)
                screen.hide_started.connect(_on_screen_transition_started)
                screen.show_finished.connect(_on_screen_show_finished)
                screen.hide_finished.connect(_on_screen_transition_finished)
        _layout()


func _process(delta: float) -> void:
        if _transitioning:
                return
        _tick_glitch(_score_label, true, delta)
        var shown := PlayerScore.pending > 0
        _tick_glitch(_added_label, shown, delta)
        _tick_glitch(_multiplier_label, shown, delta)


func _tick_glitch(label: Label, shown: bool, delta: float) -> void:
        var mat := label.material as ShaderMaterial
        if mat == null:
                return
        var current: float = _materialize.get(label, 1.0)
        current = move_toward(current, 1.0 if shown else 0.0, MATERIALIZE_SPEED * delta)
        _materialize[label] = current
        mat.set_shader_parameter("materialize", current)
        var spike: float = _spikes.get(label, 0.0)
        spike = maxf(spike - GLITCH_DECAY_SPEED * delta, 0.0)
        _spikes[label] = spike
        mat.set_shader_parameter("glitch_intensity", GLITCH_BASELINE + spike)


func _pulse(label: Label) -> void:
        var old: Tween = _pulse_tweens.get(label)
        if old != null and old.is_valid():
                old.kill()
        label.pivot_offset = label.size / 2.0
        label.scale = Vector2.ONE * PULSE_PEAK
        var tween := create_tween()
        tween.tween_property(label, "scale", Vector2.ONE, PULSE_DURATION) \
                        .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        _pulse_tweens[label] = tween


func _spike(label: Label) -> void:
        _spikes[label] = GLITCH_SPIKE


func _on_score_awarded(_gained: int, _multiplier: float) -> void:
        _pulse(_added_label)
        _pulse(_multiplier_label)
        _spike(_added_label)
        _spike(_multiplier_label)


func _on_added_updated(pending: int, multiplier: float) -> void:
        if pending <= 0:
                return
        _multiplier = multiplier
        _added_label.text = _format_added(pending)
        _multiplier_label.text = _format_multiplier(multiplier)
        _layout()


func _on_added_merged(_merged: int) -> void:
        _pulse(_score_label)
        _spike(_score_label)
        _kill_merge()
        var from_total := _displayed_score
        var to_total := float(PlayerScore.current)
        if is_equal_approx(from_total, to_total):
                return
        _merge_tween = create_tween()
        _merge_tween.tween_method(_render_displayed_score, from_total, to_total, MERGE_DURATION) \
                        .set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _render_displayed_score(value: float) -> void:
        _displayed_score = value
        _score_label.text = _format_score(roundi(value))
        _layout()


func _on_score_changed(current: int) -> void:
        if _merge_tween != null and _merge_tween.is_valid() and current > 0:
                return
        _kill_merge()
        _displayed_score = float(current)
        _score_label.text = _format_score(current)
        _layout()


func _kill_merge() -> void:
        if _merge_tween != null and _merge_tween.is_valid():
                _merge_tween.kill()


func _on_screen_transition_started() -> void:
        _transitioning = true


func _on_screen_show_finished() -> void:
        _transitioning = false
        _sync_materialize()


func _on_screen_transition_finished() -> void:
        _transitioning = false
        _sync_materialize()


func _sync_materialize() -> void:
        _materialize[_score_label] = 1.0
        _materialize[_added_label] = 1.0
        _materialize[_multiplier_label] = 1.0


func _layout() -> void:
        _fit(_score_label)
        _fit(_added_label)
        _fit(_multiplier_label)
        _added_label.position = Vector2(_score_label.size.x + GAP, 0.0)
        _multiplier_label.position = _added_label.position \
                        + Vector2(_added_label.size.x - _multiplier_label.size.x,
                                        -_multiplier_label.size.y + BADGE_LIFT)


func _fit(label: Label) -> void:
        label.size = label.get_minimum_size()
        label.pivot_offset = label.size / 2.0


func _find_screen() -> MenuScreen:
        var node: Node = get_parent()
        while node != null:
                if node is MenuScreen:
                        return node as MenuScreen
                node = node.get_parent()
        return null


func _format_score(value: int) -> String:
        if value < 10000:
                return "%04d" % value
        return _format_compact(value)


func _format_added(value: int) -> String:
        if value < 10000:
                return "+%d" % value
        return "+%s" % _format_compact(value)


func _format_multiplier(multiplier: float) -> String:
        return "x%.1f" % multiplier


func _format_compact(value: int) -> String:
        if value < 1000000:
                return "%.1fK" % (float(value) / 1000.0)
        if value < 1000000000:
                return "%.1fM" % (float(value) / 1000000.0)
        return "%.1fB" % (float(value) / 1000000000.0)
