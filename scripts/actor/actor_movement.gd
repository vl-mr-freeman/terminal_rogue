class_name ActorMovement extends CharacterBody2D

signal direction_changed(direction: Vector2)

@export_group("Motion")
@export_range(0.0, 1000.0, 1.0) var speed := 150.0
@export_range(0.0, 100.0, 0.1) var acceleration := 5.0
@export_range(0.0, 100.0, 0.1) var deceleration := 10.0
@export var enabled := true

var direction := Vector2.ZERO:
	get:
		return _direction
	set(value):
		var wanted := value.normalized() if enabled else Vector2.ZERO
		if wanted == _last_reported:
			return
		_last_reported = wanted
		_direction = wanted
		direction_changed.emit(_direction)

var speed_multiplier := 1.0
var _direction := Vector2.ZERO
var _last_reported := Vector2.ZERO


func _ready() -> void:
	var input := get_node_or_null("PlayerInput") as PlayerInput
	if input:
		input.move_direction_changed.connect(_on_move_direction_changed)
	var navigation := get_node_or_null("NavigationAgent2D") as TargetNavigation
	if navigation:
		navigation.move_direction_changed.connect(_on_move_direction_changed)


func _on_move_direction_changed(value: Vector2) -> void:
	direction = value


func enable() -> void:
	enabled = true


func disable() -> void:
	enabled = false
	direction = Vector2.ZERO


func _physics_process(delta: float) -> void:
	var rate := acceleration if _direction != Vector2.ZERO else deceleration
	velocity = velocity.lerp(_direction * speed * speed_multiplier, rate * delta)
	move_and_slide()
