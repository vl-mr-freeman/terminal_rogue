class_name GlitchTrail
extends Sprite2D
## Glitch shadow helper, attached to the "Shadow" sprite of actors and floor items.
##
## - Randomizes the flicker phase of the shadow glitch material, so every
##   instance glitters with its own pattern instead of all in sync.
## - While the owner moves, drops small glitch blobs at its feet which fade out,
##   leaving a short glitchy strip on the floor behind the actor.

@export_group("Trail")
@export var trail_enabled := true
@export_range(2.0, 32.0, 0.5) var spawn_distance := 6.0
@export_range(0.1, 3.0, 0.05) var piece_lifetime := 0.55
@export_range(0.0, 0.5, 0.01) var piece_fade_delay_max := 0.15
@export_range(0.0, 2.0, 0.05) var piece_scale_min := 0.5
@export_range(0.0, 2.0, 0.05) var piece_scale_max := 0.8
@export_range(0.0, 1.0, 0.05) var piece_alpha := 0.85
@export var piece_jitter := Vector2(3.0, 2.0)
@export_range(4, 128) var max_pieces := 48

var _previous_position := Vector2.ZERO
var _accumulated_distance := 0.0
var _piece_material: ShaderMaterial
var _pieces: Array[Node] = []


func _ready() -> void:
	_previous_position = global_position
	if material is ShaderMaterial:
		material = material.duplicate()
		material.set_shader_parameter(&"phase", randf() * 100.0)
		_piece_material = material.duplicate()


func _process(_delta: float) -> void:
	var position_now := global_position
	var moved := position_now.distance_to(_previous_position)
	_previous_position = position_now
	if not trail_enabled or not is_visible_in_tree() or moved <= 0.0:
		return
	_accumulated_distance += moved
	if _accumulated_distance < spawn_distance:
		return
	_accumulated_distance = 0.0
	_spawn_piece(position_now)


func _spawn_piece(at: Vector2) -> void:
	var container := _trail_container()
	if container == null or texture == null or _piece_material == null:
		return
	var piece := Sprite2D.new()
	piece.texture = texture
	piece.offset = offset
	piece.scale = Vector2.ONE * randf_range(piece_scale_min, piece_scale_max)
	piece.modulate = Color(1.0, 1.0, 1.0, piece_alpha)
	piece.z_index = z_index
	piece.z_as_relative = false
	container.add_child(piece)
	piece.global_position = at + Vector2(
		randf_range(-piece_jitter.x, piece_jitter.x),
		randf_range(-piece_jitter.y, piece_jitter.y)
	)
	var piece_material := _piece_material.duplicate() as ShaderMaterial
	piece_material.set_shader_parameter(&"phase", randf() * 100.0)
	piece.material = piece_material
	_pieces.append(piece)
	_prune_pieces()
	var tween := piece.create_tween()
	tween.tween_interval(randf_range(0.0, piece_fade_delay_max))
	tween.tween_property(piece, "modulate:a", 0.0, piece_lifetime)
	tween.tween_callback(piece.queue_free)


func _trail_container() -> Node:
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	if owner != null and owner.get_parent() != null:
		return owner.get_parent()
	return get_parent()


func _prune_pieces() -> void:
	var alive: Array[Node] = []
	for piece in _pieces:
		if is_instance_valid(piece):
			alive.append(piece)
	_pieces = alive
	while _pieces.size() > max_pieces:
		var oldest: Node = _pieces.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
