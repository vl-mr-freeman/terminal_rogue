class_name ActorMovement extends CharacterBody2D

signal direction_changed(direction: Vector2)

@export_group("Motion")
@export_range(0.0, 1000.0, 1.0) var speed := 150.0
@export_range(0.0, 100.0, 0.1) var acceleration := 5.0
@export_range(0.0, 100.0, 0.1) var deceleration := 10.0
# Замедление после смерти (disable): труп продолжает скользить в ту
# сторону, куда шёл, и плавно останавливается. Чем больше значение,
# тем быстрее остановка.
@export_range(0.0, 100.0, 0.1) var death_deceleration := 4.0
@export var enabled := true

var direction := Vector2.ZERO:
	get:
		return _direction
	set(value):
		if _drifting:
			return
		var wanted := value.normalized() if enabled else Vector2.ZERO
		if wanted == _last_reported:
			return
		_last_reported = wanted
		_direction = wanted
		direction_changed.emit(_direction)

var speed_multiplier := 1.0
var _direction := Vector2.ZERO
var _last_reported := Vector2.ZERO
var _drifting := false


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
	_drifting = false


func disable() -> void:
	enabled = false
	# Смерть: не обнуляем направление сразу - труп по инерции продолжает
	# идти туда, куда шёл, и быстро замедляется (см. death_deceleration).
	_drifting = true


func _physics_process(delta: float) -> void:
	if _drifting:
		velocity = velocity.lerp(Vector2.ZERO, death_deceleration * delta)
		if velocity.length() < 2.0:
			velocity = Vector2.ZERO
			_drifting = false
		move_and_slide()
		return
	var rate := acceleration if _direction != Vector2.ZERO else deceleration
	velocity = velocity.lerp(_direction * speed * speed_multiplier, rate * delta)
	move_and_slide()
