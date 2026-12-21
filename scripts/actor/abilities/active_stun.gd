class_name ActiveStun extends ActiveEffect

@export var sparks_sheet: Texture2D
var _sparks: Array[AbilityVfx] = []
var _targets: Array[ActorMovement] = []


func try_start(actor: ActorMovement) -> bool:
	for health in ActorHealth.opponents_of_player(actor):
		var target := health.get_parent() as ActorMovement
		if not target:
			continue
		_targets.append(target)
		_set_stun(target, true)
		var sparks := AbilityVfx.play(target, sparks_sheet, Vector2i(4, 2), 0.08, true)
		if sparks:
			_sparks.append(sparks)
			health.died.connect(sparks.stop.unbind(2), CONNECT_ONE_SHOT)
	return not _targets.is_empty()


func finish() -> void:
	for sparks in _sparks:
		if is_instance_valid(sparks):
			sparks.stop()
	_sparks.clear()
	for target in _targets:
		if is_instance_valid(target):
			_set_stun(target, false)
	_targets.clear()


func _set_stun(target: ActorMovement, value: bool) -> void:
	target.stunned = value
	var control := target.get_node_or_null("WeaponControl") as WeaponControl
	if control:
		control.stunned = value
