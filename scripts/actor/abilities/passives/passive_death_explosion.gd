class_name PassiveDeathExplosion extends PassiveEffect

## Пассивка 04 «Взрыв врагов»: с шансом explosion_chance убитый враг взрывается,
## наносит enemy_damage врагам в радиусе explosion_radius и self_damage владельцу.
## После срабатывания взрыв уходит в explosion_cooldown и не может сработать снова,
## пока таймер не освободится (кулдаун считается только от реального взрыва).

@export_range(0.0, 1.0, 0.01) var explosion_chance := 0.25
@export_range(0.0, 500.0, 1.0) var explosion_radius := 80.0
@export_range(0.0, 500.0, 1.0) var enemy_damage := 30.0
@export_range(0.0, 500.0, 1.0) var self_damage := 10.0
@export_range(0.0, 60.0, 0.1) var explosion_cooldown := 8.0
@export var explosion_texture: Texture2D

var _cooldown_timer: Timer


func _bind() -> void:
	_cooldown_timer = Timer.new()
	_cooldown_timer.one_shot = true
	_cooldown_timer.wait_time = maxf(explosion_cooldown, 0.01)
	add_child(_cooldown_timer)
	_health.killed.connect(_on_killed)


func _on_killed(target: ActorHealth, allow_chain: bool) -> void:
	if not allow_chain or not target.is_in_group("Enemy"):
		return
	if not _cooldown_timer.is_stopped():
		return
	if randf() >= explosion_chance:
		return
	_cooldown_timer.start()
	_detonate(target)


func _detonate(origin: ActorHealth) -> void:
	var center := origin.global_position
	_show_explosion(center)
	for target in get_tree().get_nodes_in_group("Enemy"):
		if (
			target is ActorHealth
			and target != origin
			and target.global_position.distance_to(center) <= explosion_radius
		):
			target.damage(enemy_damage, _health, 0.0, false)
	if _health.global_position.distance_to(center) <= explosion_radius:
		_health.damage(self_damage, null, 1.0, false)


func _show_explosion(center: Vector2) -> void:
	var world := get_tree().current_scene
	if world == null or explosion_texture == null:
		return
	var effect := Sprite2D.new()
	effect.texture = explosion_texture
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
