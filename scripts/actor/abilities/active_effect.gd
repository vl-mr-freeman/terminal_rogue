class_name ActiveEffect extends Node

signal finish_requested

@export var reward_id: String
@export var icon: Texture2D
@export_range(0.01, 60.0, 0.01) var duration := 5.0
@export_range(0.01, 60.0, 0.01) var cooldown := 10.0


## Отказ не расходует заряд. Эффект проверяет свои условия до запуска.
func try_start(_actor: ActorMovement) -> bool:
	return false


func finish() -> void:
	pass

func cancel() -> void:
	finish()
