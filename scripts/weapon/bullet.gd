class_name Bullet extends Node2D

@export var damage := 10
@export var max_distance_range := Vector2(500, 800)
@export var speed_range := Vector2(500, 700)

var _speed := 500.0
var _direction := Vector2.ZERO
var _max_distance := 750.0
var _distance_traveled := 0.0

var _source: ActorHealth

func initialize(direction: Vector2, source: ActorHealth = null) -> void:
	_source = source
	_direction = direction
	_speed = randf_range(speed_range.x, speed_range.y)
	_max_distance = randf_range(max_distance_range.x, max_distance_range.y)
	rotation = direction.angle()

func _physics_process(delta) -> void:
	var movement = _direction * _speed * delta
	position += movement

	_distance_traveled += movement.length()
	if _distance_traveled >= _max_distance:
		_on_damage(null)

func _on_damage(damaged: Node2D) -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	_apply_hit(damaged)

func _apply_hit(target: Node2D) -> void:
	if target is ActorHealth:
		target.damage(damage, _source if is_instance_valid(_source) else null)
	elif target and target.has_method("damage"):
		target.damage(damage)

func _on_area_2d_body_entered(body: Node2D) -> void:
	_on_damage(body)

func _on_area_2d_area_entered(area: Area2D) -> void:
	_on_damage(area)
