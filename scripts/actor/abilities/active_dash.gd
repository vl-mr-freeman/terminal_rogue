class_name ActiveDash extends ActiveEffect

@export_range(1.0, 500.0, 1.0) var distance := 100.0
@export var depart_sheet: Texture2D
@export var arrive_sheet: Texture2D
var _actor: ActorMovement
var _depart: AbilityVfx
var _arrive: AbilityVfx
var _layers: Dictionary[CanvasItem, int] = {}


func try_start(actor: ActorMovement) -> bool:
	if not actor.begin_dash(distance, duration):
		return false
	_actor = actor
	if not depart_sheet or not arrive_sheet:
		return true
	_depart = AbilityVfx.play(actor, depart_sheet, Vector2i(5, 1), 0.015)
	_arrive = AbilityVfx.play(actor, arrive_sheet, Vector2i(5, 1), 0.015, false, 0.075)
	if _depart and _arrive:
		var origin := _depart.global_position
		_depart.top_level = true
		_depart.global_position = origin
		# Маска не мешает щиту и экипировке менять собственную видимость.
		for path in ["AnimatedSprite2D", "Shield", "Shadow", "ActorAimer (Front)", "ActorAimer (Back)"]:
			var item := actor.get_node_or_null(path) as CanvasItem
			if item:
				_layers[item] = item.visibility_layer
				item.visibility_layer = 0
	return true


func finish() -> void:
	for visual in [_depart, _arrive]:
		if is_instance_valid(visual):
			visual.stop()
	for item in _layers:
		if is_instance_valid(item):
			item.visibility_layer = _layers[item]
	_layers.clear()
	if is_instance_valid(_actor):
		_actor.cancel_dash()
	_actor = null
