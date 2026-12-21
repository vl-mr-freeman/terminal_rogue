class_name DebuffDataLeak extends DebuffEffect

## Дебаф «Утечка данных» (аналог кровотечения в стиле игры).
## Когда актёр получает урон, с шансом proc_chance (по умолчанию 1%)
## на него накладывается утечка: в течение duration (10 сек) здоровье
## вытекает по health_drain_per_tick (доля от максимального HP) каждые
## tick_interval секунд. Утечка просачивается сквозь щит (armor_pierce),
## но здоровье не опускается ниже health_floor_ratio от максимума (N),
## поэтому умереть от утечки невозможно — она лишь выталкивает к порогу.
## Повторное срабатывание во время активной утечки обновляет таймер.

@export_group("Proc")
## Вероятность наложения при получении урона (0.01 = 1%).
@export_range(0.0, 1.0, 0.001) var proc_chance := 0.01
@export_group("Leak")
## Доля от максимального здоровья, вытекающая за один тик (0.02 = 2%).
@export_range(0.0, 1.0, 0.001) var health_drain_per_tick := 0.02
## Интервал между тиками утечки, секунды.
@export_range(0.1, 10.0, 0.05) var tick_interval := 1.0
## Порог N: доля от максимального здоровья, ниже которой утечка не опускает HP.
@export_range(0.0, 1.0, 0.01) var health_floor_ratio := 0.25
## Подцветка актёра, пока утечка активна.
@export var leak_tint := Color(1.0, 0.4, 0.5)

var _tick_timer: Timer
var _sprite: Node2D
var _sprite_modulate := Color.WHITE


func _bind() -> void:
	_health.damaged.connect(_on_host_damaged)


func _on_host_damaged(_amount: float, _absorbed: float) -> void:
	if proc_chance <= 0.0 or _health.is_dead():
		return
	if randf() < proc_chance:
		start()


func _on_started() -> void:
	if _tick_timer == null:
		_tick_timer = Timer.new()
		_tick_timer.wait_time = tick_interval
		_tick_timer.timeout.connect(_on_tick)
		add_child(_tick_timer)
	_tick_timer.start(tick_interval)
	_apply_tint()


func _on_expired() -> void:
	if _tick_timer != null:
		_tick_timer.stop()
	_restore_tint()


func _on_tick() -> void:
	if _health == null or _health.is_dead():
		return
	var health_floor := _health.health_max * health_floor_ratio
	var drain := _health.health_max * health_drain_per_tick
	# armor_pierce = 1.0: утечка идёт напрямую по здоровью, минуя щит;
	# minimum_hp = health_floor гарантирует, что смерть от утечки невозможна.
	_health.damage(drain, null, health_floor, false, 1.0)


func _apply_tint() -> void:
	_sprite = _find_sprite()
	if _sprite != null:
		_sprite_modulate = _sprite.modulate
		_sprite.modulate = leak_tint


func _restore_tint() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		_sprite.modulate = _sprite_modulate
	_sprite = null


func _find_sprite() -> Node2D:
	var host := _health.get_parent()
	if host == null:
		return null
	for child in host.get_children():
		if child is AnimatedSprite2D:
			return child
	return null
