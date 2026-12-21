extends Node

const SCORE_PER_ENEMY := 10

signal score_changed(current: int)

signal score_awarded(gained: int, multiplier: float)

signal added_updated(pending: int, multiplier: float)

signal added_merged(pending: int)

@export var combo: ScoreCombo

var current := 0:
        set(value):
                current = maxi(value, 0)
                score_changed.emit(current)

var pending := 0
var _last_award_time := -1000.0


func _enter_tree() -> void:
        if combo == null:
                combo = ScoreCombo.new()
        GameEvents.enemy_killed.connect(add_for_enemy_kill)
        GameEvents.world_evaporated.connect(reset_run)


func _process(delta: float) -> void:
        combo.tick(delta)
        if pending > 0 and _now() - _last_award_time >= combo.merge_delay:
                var merged := pending
                pending = 0
                added_merged.emit(merged)


func award(points: int) -> void:
        if points <= 0:
                return
        var multiplier := combo.register_hit()
        var gained := maxi(1, roundi(points * multiplier))
        pending += gained
        current += gained
        _last_award_time = _now()
        score_awarded.emit(gained, multiplier)
        added_updated.emit(pending, multiplier)


func add(points: int) -> void:
        award(points)


func add_for_enemy_kill(by_ally := false) -> void:
        award(roundi(SCORE_PER_ENEMY * 0.5) if by_ally else SCORE_PER_ENEMY)


func reset_run() -> void:
        pending = 0
        _last_award_time = -1000.0
        combo.reset()
        current = 0
        added_updated.emit(0, combo.multiplier_min)


func _now() -> float:
        return float(Time.get_ticks_msec()) / 1000.0
