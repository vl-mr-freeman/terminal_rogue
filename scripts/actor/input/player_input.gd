class_name PlayerInput
extends Node
## Компонент ввода игрока: единственный, кто читает Input и глобальный
## gameplay-lock. Никакой игровой логики — только факты наружу сигналами.
## Соединения с остальными компонентами — в сцене ([connection]).

signal move_direction_changed(direction: Vector2)
signal shoot_active_changed(active: bool)
signal interact_pressed()
signal ability_pressed()

var _locked := true
var _last_move := Vector2.ZERO
var _shooting := false


func _ready() -> void:
        GameEvents.gameplay_locked.connect(_set_gameplay_locked.bind(true))
        GameEvents.gameplay_unlocked.connect(_set_gameplay_locked.bind(false))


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
        _emit_move(Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized())
        var shooting := Input.is_action_pressed("shoot")
        if shooting != _shooting:
                _shooting = shooting
                shoot_active_changed.emit(shooting)


func _emit_move(direction: Vector2) -> void:
        if direction != _last_move:
                _last_move = direction
                move_direction_changed.emit(direction)
