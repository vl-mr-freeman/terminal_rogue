class_name ActiveDecoy extends ActiveEffect

@export var explosion_texture: Texture2D
@export var spawn_distance := 48.0
@export var explosion_radius := 80.0
@export var enemy_damage := 75.0
@export var self_damage := 20.0
var _owner: ActorHealth
var _decoy: Node2D

func try_start(actor: ActorMovement) -> bool:
	var heading := actor.last_heading
	var collider := actor.get_node_or_null("CollisionShape2D (Collider)") as CollisionShape2D
	var sprite := actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if heading.is_zero_approx() or not collider or not collider.shape or not sprite:
		return false
	_owner = ActorHealth.resolve(actor)
	if not _owner or not get_tree().current_scene:
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collider.shape
	query.transform = collider.global_transform
	query.collision_mask = 3
	query.exclude = [actor.get_rid()]
	query.motion = heading * spawn_distance
	var space := actor.get_world_2d().direct_space_state
	var motion := space.cast_motion(query)
	var distance := spawn_distance * motion[0]
	query.motion = Vector2.ZERO
	while distance >= 16.0:
		query.transform = collider.global_transform.translated(heading * distance)
		if space.intersect_shape(query, 1).is_empty():
			break
		distance -= 2.0
	if distance < 16.0:
		return false
	_decoy = Node2D.new()
	_decoy.name = "Decoy"
	var image := AnimatedSprite2D.new()
	image.sprite_frames = sprite.sprite_frames
	image.animation = sprite.animation
	image.frame = sprite.frame
	image.flip_h = sprite.flip_h
	image.position = sprite.position
	image.offset = sprite.offset
	_decoy.add_child(image)
	var target := EnemyDecoyTarget.new()
	target.collision_layer = 32
	target.collision_mask = 0
	target.monitoring = false
	target.position = sprite.position + sprite.offset
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	shape.shape = circle
	target.add_child(shape)
	_decoy.add_child(target)
	get_tree().current_scene.add_child(_decoy)
	_decoy.global_position = actor.global_position + heading * distance
	return true

func finish() -> void:
	if is_instance_valid(_decoy) and is_instance_valid(_owner):
		var center := _decoy.global_position
		cancel()
		AbilityExplosion.detonate(_owner, center, explosion_radius, enemy_damage, self_damage, 0.85, explosion_texture)

func cancel() -> void:
	if is_instance_valid(_decoy):
		_decoy.queue_free()
		_decoy.hide()
	_decoy = null
