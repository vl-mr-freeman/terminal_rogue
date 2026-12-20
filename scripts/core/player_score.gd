extends Node

enum Reason { ENEMY_KILL }

signal score_changed(current: int)

signal pending_changed(pending: int)

signal multiplier_changed(multiplier: float)

signal award_received(reason: Reason, amount: int)

signal merge_started(from_total: int, to_total: int)

var current := 0:
        set(value):
                current = maxi(value, 0)
                score_changed.emit(current)

var pending := 0:
        set(value):
                pending = maxi(value, 0)
                pending_changed.emit(pending)

var multiplier := 1.0:
        set(value):
                multiplier = maxf(value, 1.0)
                multiplier_changed.emit(multiplier)

var _payouts := {
        Reason.ENEMY_KILL: 10,
}


func _enter_tree() -> void:
        GameEvents.enemy_killed.connect(_on_enemy_killed)
        GameEvents.world_evaporated.connect(reset_run)


func award(reason: Reason) -> void:
        if not _payouts.has(reason):
                return
        var base := int(_payouts[reason])
        var amount := roundi(float(base) * multiplier)
        if amount <= 0:
                return
        pending += amount
        award_received.emit(reason, amount)


func commit_pending() -> void:
        if pending <= 0:
                return
        var from_total := current
        current += pending
        pending = 0
        merge_started.emit(from_total, current)


func reset_run() -> void:
        multiplier = 1.0
        pending = 0
        current = 0


func _on_enemy_killed() -> void:
        award(Reason.ENEMY_KILL)
