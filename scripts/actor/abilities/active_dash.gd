class_name ActiveDash extends ActiveEffect

@export_range(1.0, 500.0, 1.0) var distance := 100.0
var _actor: ActorMovement


func try_start(actor: ActorMovement) -> bool:
	_actor = actor
	return actor.begin_dash(distance, duration)


func finish() -> void:
	if is_instance_valid(_actor):
		_actor.cancel_dash()
