class_name AbilityExplosion extends RefCounted

static func detonate(owner: ActorHealth, center: Vector2, radius: float,
		enemy_damage: float, self_damage: float, limit: float, texture: Texture2D,
		origin: ActorHealth = null, minimum_self_hp := 0.0) -> void:
	if not is_instance_valid(owner) or not owner.is_inside_tree():
		return
	_show(owner.get_tree().current_scene, center, texture)
	for target in ActorHealth.opponents_of_player(owner):
		if target != origin and target.global_position.distance_to(center) <= radius:
			_damage(target, enemy_damage, owner, limit)
	if owner.global_position.distance_to(center) <= radius:
		_damage(owner, self_damage, null, limit, minimum_self_hp)

static func _damage(target: ActorHealth, amount: float, source: ActorHealth,
		limit: float, minimum_hp := 0.0) -> void:
	var multiplier := target.get_incoming_multiplier()
	if is_instance_valid(source):
		multiplier *= source.get_outgoing_multiplier()
	if multiplier <= 0.0:
		return
	var cap := (target.health_max + target.protection_max) * limit
	target.damage(minf(amount, cap / multiplier), source, minimum_hp, false)

static func _show(world: Node, center: Vector2, texture: Texture2D) -> void:
	if not world or not texture:
		return
	var effect := Sprite2D.new()
	effect.texture = texture
	effect.hframes = 4
	effect.vframes = 3
	world.add_child(effect)
	effect.global_position = center
	var animation := effect.create_tween()
	for frame in range(1, 12):
		animation.tween_interval(0.03)
		animation.tween_callback(effect.set_frame.bind(frame))
	animation.tween_interval(0.03)
	animation.tween_callback(effect.queue_free)
