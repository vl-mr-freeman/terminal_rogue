class_name TargetNavigation
extends NavigationAgent2D
## «Куда идти» для врага: цель + джиттер, расчёт направления пути.
## Цель задаётся извне (aim-детектор, соединение сигнала в сцене,
## метод set_target_node), готовое направление движения наружу — сигналом
## move_direction_changed (его слушает ActorMovement через связку).

signal move_direction_changed(direction: Vector2)

@export var jitter_radius_range := Vector2(75.0, 125.0)
@export var jitter_update_interval_range := Vector2(0.5, 0.75)

@onready var _jitter_timer := Timer.new()

var _target_node: Node2D
var _current_jitter := Vector2.ZERO
var _last_direction := Vector2.ZERO


func _ready() -> void:
	_jitter_timer.wait_time = randf_range(jitter_update_interval_range.x, jitter_update_interval_range.y)
	_jitter_timer.autostart = true
	_jitter_timer.timeout.connect(_update_jitter)
	add_child(_jitter_timer)


## Задать цель движения (Node2D или null — идти в финальную точку).
func set_target_node(node: Node2D) -> void:
	_target_node = node


func _update_jitter() -> void:
	_jitter_timer.wait_time = randf_range(jitter_update_interval_range.x, jitter_update_interval_range.y)
	var random_angle := randf_range(0, TAU)
	var jitter_radius := randf_range(jitter_radius_range.x, jitter_radius_range.y)
	_current_jitter = Vector2(cos(random_angle), sin(random_angle)) * jitter_radius


func _get_target_position() -> Vector2:
	if _target_node != null and is_instance_valid(_target_node) and _target_node.is_inside_tree():
		return _target_node.global_position + _current_jitter
	return get_final_position() + _current_jitter


func _physics_process(_delta: float) -> void:
	target_position = _get_target_position()

	var direction := Vector2.ZERO
	if not is_navigation_finished():
		direction = get_parent().global_position.direction_to(get_next_path_position())
	if direction != _last_direction:
		_last_direction = direction
		move_direction_changed.emit(direction)
