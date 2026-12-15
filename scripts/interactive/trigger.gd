class_name Trigger extends Node2D

signal inside_changed(inside: bool)

@export var global_class_events: String = "GameEvents"
@export var global_class_method: String = ""
@export var hold_time := 3.0

@onready var _area: Area2D = $"Area2D"

var _hold := 0.0
var _inside := false
var _fired := false

## 0..1 — сколько игрок уже выстоял. Понадобится для плавного глитча.
func get_progress() -> float:
	if hold_time <= 0.0:
		return 1.0 if _inside else 0.0
	return _hold / maxf(hold_time, 0.01)

func _ready() -> void:
	_area.area_exited.connect(_on_area_exited)

func _on_area_2d_area_entered(area: Area2D) -> void:
	if _fired or not area.get_parent().is_in_group(&"Player"):
		return
	_inside = true
	inside_changed.emit(true)

func _on_area_2d_area_shape_entered(_rid: RID, area: Area2D, _shape_index: int, _local_shape_index: int) -> void:
	_on_area_2d_area_entered(area)

func _on_area_exited(area: Area2D) -> void:
	if area.get_parent().is_in_group(&"Player"):
		_inside = false
		_hold = 0.0
		inside_changed.emit(false)

func _physics_process(delta: float) -> void:
	if not _inside or _fired or hold_time <= 0.0:
		return
	_hold += delta
	if _hold < hold_time:
		return
	_hold = hold_time
	_fired = true
	_fire()

func _fire() -> void:
	if global_class_events.is_empty() or global_class_method.is_empty():
		return
	var bus := get_tree().root.get_node_or_null(NodePath(global_class_events))
	if bus == null:
		push_warning("Trigger: шина '%s' не найдена" % global_class_events)
		return
	bus.emit_signal(global_class_method)
