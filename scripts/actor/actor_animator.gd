class_name ActorAnimator
extends AnimationTree

var movement_blend_position := Vector2.ZERO


func _ready() -> void:
	var movement := get_parent() as ActorMovement
	if movement:
		movement.direction_changed.connect(_on_direction_changed)
		if movement.is_in_group("Enemy"):
			callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func _on_direction_changed(direction: Vector2) -> void:
	movement_blend_position = direction


func _process(delta: float) -> void:
	if movement_blend_position.length() > 0:
		set("parameters/walk/blend_position", movement_blend_position)
		set("parameters/conditions/is_walking", true)
		set("parameters/conditions/is_idle", false)
	else:
		set("parameters/conditions/is_walking", false)
		set("parameters/conditions/is_idle", true)
	if get_parent().is_in_group("Enemy"):
		advance(delta * ActiveSlowTime.actor_rate(get_parent()))
