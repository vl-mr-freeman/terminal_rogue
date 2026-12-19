class_name ActorMovement
extends CharacterBody2D
## Компонент перемещения. Скрипт висит ПРЯМО на CharacterBody2D — корне сцены
## актёра (никаких @export character_body и дочерних прокси-узлов).
##
## «Куда идти» решают входные компоненты кластера управления (PlayerInput для
## игрока, TargetNavigation для врага); они не знают друг о друге и сообщают
## направление наружу сигналом. Соединения сигналов и гейт жизненного цикла —
## в сцене ([connection]): например EnemyLifecycle.materialized → enable().

## Направление поменялось (нормированный вектор; ZERO = стоим).
signal direction_changed(direction: Vector2)

@export_group("Motion")
@export_range(0.0, 1000.0, 1.0) var speed := 150.0
@export_range(0.0, 100.0, 0.1) var acceleration := 5.0
@export_range(0.0, 100.0, 0.1) var deceleration := 10.0

## Выключенный актёр стоит на месте (гейт жизненного цикла: спавн/смерть врага).
@export var enabled := true

var _direction := Vector2.ZERO
var _speed_multiplier := 1.0
var _last_reported := Vector2.ZERO


## Задать желаемое направление движения (обычно из сигнала input-компонента).
## Направление на выключенного актёра не действует (стоит на месте).
func set_direction(direction: Vector2) -> void:
        var wanted := direction.normalized() if enabled else Vector2.ZERO
        if wanted != _last_reported:
                _last_reported = wanted
                _direction = wanted
                direction_changed.emit(_direction)


func enable() -> void:
        enabled = true


## Выключить и сразу остановиться.
func disable() -> void:
        enabled = false
        set_direction(Vector2.ZERO)


func set_speed_multiplier(value: float) -> void:
        _speed_multiplier = value


func _physics_process(delta: float) -> void:
        var rate := acceleration if _direction != Vector2.ZERO else deceleration
        velocity = velocity.lerp(_direction * speed * _speed_multiplier, rate * delta)
        move_and_slide()
