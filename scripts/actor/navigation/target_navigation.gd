class_name TargetNavigation
extends NavigationAgent2D

signal move_direction_changed(direction: Vector2)

@export var jitter_radius_range := Vector2(75.0, 125.0)
@export var jitter_update_interval_range := Vector2(0.5, 0.75)
@onready var _jitter_timer := Timer.new()

var target_node: Node2D
var _current_jitter := Vector2.ZERO
var _last_direction := Vector2.ZERO
var _time_rate := 1.0


func _ready() -> void:
	_jitter_timer.wait_time = randf_range(jitter_update_interval_range.x, jitter_update_interval_range.y) / _time_rate
	_jitter_timer.autostart = true
	_jitter_timer.timeout.connect(_update_jitter)
	add_child(_jitter_timer)
	var detector := get_node_or_null("../Aim Detector") as ActorDetector
	if detector:
		detector.nearest_target_changed.connect(_on_nearest_target_changed)


func _on_nearest_target_changed(target: Node2D) -> void:
	target_node = target


func _update_jitter() -> void:
	_jitter_timer.wait_time = randf_range(jitter_update_interval_range.x, jitter_update_interval_range.y) / _time_rate
	var random_angle := randf_range(0, TAU)
	var jitter_radius := randf_range(jitter_radius_range.x, jitter_radius_range.y)
	_current_jitter = Vector2(cos(random_angle), sin(random_angle)) * jitter_radius


func _get_target_position() -> Vector2:
	if target_node != null and is_instance_valid(target_node) and target_node.is_inside_tree():
		return target_node.global_position + _current_jitter
	return get_final_position() + _current_jitter


func _physics_process(_delta: float) -> void:
	var next_rate := ActiveSlowTime.actor_rate(get_parent())
	if next_rate != _time_rate:
		var ratio := _time_rate / next_rate
		var remaining := _jitter_timer.time_left * ratio
		var interval := _jitter_timer.wait_time * ratio
		if remaining > 0.0:
			_jitter_timer.start(remaining)
		_jitter_timer.wait_time = interval
		_time_rate = next_rate
	target_position = _get_target_position()
	var direction := Vector2.ZERO
	if not is_navigation_finished():
		direction = get_parent().global_position.direction_to(get_next_path_position())
	if direction != _last_direction:
		_last_direction = direction
		move_direction_changed.emit(direction)
