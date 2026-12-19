class_name Bullet extends Node2D
## Снаряд. Летит вперёд до максимальной дистанции, затем исчезает.
##
## Урон наносит НЕ сам: дочерний DamageSource (Area2D «Area2D (Collider)»)
## при пересечении с ActorHealth применяет урон и сообщает сигналом hit.
## Корень снаряда по своим сигналам (area_entered/body_entered от коллайдера,
## см. сцену) только утилизируется: попал — исчез. Так система урона одна
## для пуль, гранат и будущих ловушек.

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


func _ready() -> void:
	# Кто стрелял — известно до входа в дерево (initialize до add_child).
	for child in get_children():
		if child is DamageSource:
			(child as DamageSource).source = _source


func _physics_process(delta) -> void:
	var movement = _direction * _speed * delta
	position += movement

	_distance_traveled += movement.length()
	if _distance_traveled >= _max_distance:
		_on_damage(null)


## Утилизация снаряда. Нанесение урона — забота DamageSource.
func _on_damage(_damaged: Node2D) -> void:
	if is_queued_for_deletion():
		return
	queue_free()


func _on_area_2d_body_entered(body: Node2D) -> void:
	_on_damage(body)


func _on_area_2d_area_entered(area: Area2D) -> void:
	_on_damage(area)
