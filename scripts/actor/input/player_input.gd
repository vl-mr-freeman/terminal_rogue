class_name PlayerInput
extends Node

signal move_direction_changed(direction: Vector2)

signal shoot_active_changed(active: bool)

signal interact_pressed

signal ability_pressed

var _locked := true
var _last_move := Vector2.ZERO
var _shooting := false
var _joystick_direction := Vector2.ZERO


func _ready() -> void:
	GameEvents.gameplay_locked.connect(_set_gameplay_locked.bind(true))
	GameEvents.gameplay_unlocked.connect(_set_gameplay_locked.bind(false))
	PlayerEvents.joystick_moved.connect(_on_joystick_moved)


func _set_gameplay_locked(locked: bool) -> void:
	_locked = locked
	if locked:
		_emit_move(Vector2.ZERO)
		if _shooting:
			_shooting = false
			shoot_active_changed.emit(false)


func _input(event: InputEvent) -> void:
	if _locked:
		return
	if event.is_action_pressed("equip"):
		interact_pressed.emit()
	if event.is_action_pressed("ability"):
		ability_pressed.emit()


func _process(_delta: float) -> void:
	if _locked:
		return
	var keyboard := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_emit_move((keyboard + _joystick_direction).normalized())
	var shooting := Input.is_action_pressed("shoot")
	if shooting != _shooting:
		_shooting = shooting
		shoot_active_changed.emit(shooting)


func _on_joystick_moved(direction: Vector2) -> void:
	_joystick_direction = direction.normalized() if direction.length() > 1.0 else direction


func _emit_move(direction: Vector2) -> void:
	if direction != _last_move:
		_last_move = direction
		move_direction_changed.emit(direction)
