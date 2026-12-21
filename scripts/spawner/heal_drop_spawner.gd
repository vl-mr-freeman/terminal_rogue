class_name HealDropSpawner
extends Node

## Спавн хилки для игрока после смерти врагов (вынесено из EnemyLifecycle).
##
## Класс получает уведомление о смерти врага (его позицию) и сам решает,
## упадёт ли хилка, на основе остатка здоровья игрока: чем меньше здоровья
## осталось, тем выше шанс дропа. Вероятность задаётся НЕлинейной
## S-образной кривой (Curve) в переменной drop_chance_curve - её можно
## настраивать прямо в инспекторе (autoload HealDrops):
##   X - доля потерянного здоровья игрока (0 = полный запас, 1 = почти смерть),
##   Y - шанс дропа (0..1).
## Кривая выходит на плато ниже 1.0, поэтому даже при 1% HP шанс дропа
## не превращается в 99% (типичный максимум по умолчанию - 0.6).

const HEAL_SCENE := preload("res://scenes/weapon/heal.tscn")

@export var heal_scene: PackedScene = HEAL_SCENE

## S-образная кривая вероятности дропа хилки. Если не задана, строится
## автоматически в _ready() (см. _make_default_curve).
@export var drop_chance_curve: Curve

var _player_health := 100.0
var _player_health_max := 100.0


func _enter_tree() -> void:
	PlayerEvents.health_changed.connect(_on_player_health_changed)


func _ready() -> void:
	if drop_chance_curve == null:
		drop_chance_curve = _make_default_curve()


## Вызывается из EnemyLifecycle.on_died при смерти врага.
func on_enemy_died(world_position: Vector2) -> void:
	if heal_scene == null:
		return
	if randf() >= drop_chance():
		return
	var heal := heal_scene.instantiate()
	get_tree().current_scene.add_child.call_deferred(heal)
	heal.global_position = world_position


## Текущий шанс дропа хилки: S-кривая от доли потерянного здоровья игрока.
func drop_chance() -> float:
	var curve := drop_chance_curve if drop_chance_curve != null else _make_default_curve()
	if _player_health_max <= 0.0:
		return clampf(curve.sample_baked(1.0), 0.0, 1.0)
	var lost_ratio := 1.0 - clampf(_player_health / _player_health_max, 0.0, 1.0)
	return clampf(curve.sample_baked(lost_ratio), 0.0, 1.0)


## Дефолтная S-образная (сигмоидная) кривая: почти нулевой шанс при полном
## здоровье, медленный рост в начале, быстрый в середине и выход на плато
## 0.6 при почти нулевом здоровье.
func _make_default_curve() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.35, 0.02))
	curve.add_point(Vector2(0.7, 0.25))
	curve.add_point(Vector2(1.0, 0.6))
	return curve


func _on_player_health_changed(current: float, max_value: float) -> void:
	_player_health = current
	_player_health_max = max_value
