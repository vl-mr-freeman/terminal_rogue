class_name DebuffEffect extends Node

## Базовый класс временного дебафа (аналог PassiveEffect для пассивок).
## Дебаф накладывается на актёра на заданное время: start() запускает эффект,
## когда время выходит — _on_expired() и сигнал debuff_ended.
## Повторное срабатывание, пока дебаф активен, обновляет оставшееся время.
## Вся логика конкретного дебафа хранится только в его собственном классе-наследнике.

signal debuff_started(debuff: DebuffEffect)

signal debuff_ended(debuff: DebuffEffect)

## Иконки статуса для HUD и прочих списков — как у пассивок (PassiveEffect).
@export var icon: Texture2D

@export var ui_icon: Texture2D

@export_group("Debuff")
@export var display_name: StringName = &""
@export_range(1.0, 60.0, 0.1) var duration := 10.0

var is_applied: bool:
	get:
		return _applied

var _health: ActorHealth
var _applied := false
var _duration_timer: Timer


func _ready() -> void:
	_duration_timer = Timer.new()
	_duration_timer.one_shot = true
	_duration_timer.timeout.connect(_on_duration_ended)
	add_child(_duration_timer)


func setup(host: ActorHealth) -> void:
	assert(host != null, "DebuffEffect requires an ActorHealth component")
	_health = host
	_bind()


func start() -> void:
	if _health == null or _health.is_dead():
		return
	_duration_timer.start(duration)
	if _applied:
		return
	_applied = true
	_on_started()
	debuff_started.emit(self)


func stop() -> void:
	if _duration_timer == null:
		return
	_duration_timer.stop()
	_on_duration_ended()


func display_icon() -> Texture2D:
	return ui_icon if ui_icon != null else icon


func _bind() -> void:
	pass


func _on_started() -> void:
	pass


func _on_expired() -> void:
	pass


func _on_duration_ended() -> void:
	if not _applied:
		return
	_applied = false
	_on_expired()
	debuff_ended.emit(self)
