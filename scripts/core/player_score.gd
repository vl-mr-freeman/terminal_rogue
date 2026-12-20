extends Node

const SCORE_PER_ENEMY := 10

signal score_changed(current: int)

var current := 0:
	set(value):
		current = maxi(value, 0)
		score_changed.emit(current)


func _enter_tree() -> void:
	GameEvents.enemy_killed.connect(add_for_enemy_kill)
	GameEvents.world_evaporated.connect(reset_run)


func add(points: int) -> void:
	if points <= 0:
		return
	current += points


func add_for_enemy_kill() -> void:
	add(SCORE_PER_ENEMY)


func reset_run() -> void:
	current = 0
