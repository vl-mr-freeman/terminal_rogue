class_name ActorHealth extends Area2D

signal after_take_damage(damage: float)

signal after_health_change(previous: float, current: float, max: float)
signal after_protection_change(previous: float, current: float, max: float)

@export_range(0.0, 1000.0, 1.0) var _health_max := 100.0
@export_range(0.0, 1000.0, 1.0) var _protection_max := 100.0

@onready var _health_current := _health_max
@onready var _protection_current := _protection_max

func damage(amount: float) -> void:
		var previous_health = self._health_current
		var previous_protection = self._protection_current
	
		var absorbed: float = min(amount, _protection_current)
		_protection_current -= absorbed
		_health_current = max(0.0, _health_current - (amount - absorbed))

		after_health_change.emit(previous_health, self._health_current, self._health_max)
		after_protection_change.emit(previous_protection, self._protection_current, self._protection_max)
		after_take_damage.emit(amount)

func heal(health: float, protection: float = 0.0) -> void:
		var previous_health = self._health_current
		var previous_protection = self._protection_current

		self._health_current = min(self._health_max, self._health_current + health)
		self._protection_current = min(self._protection_max, self._protection_current + protection)

		after_health_change.emit(previous_health, self._health_current, self._health_max)
		after_protection_change.emit(previous_protection, self._protection_current, self._protection_max)
		
func is_dead() -> bool:
		return _health_current <= 0

func is_protected() -> bool:
		return _protection_current > 0

func get_health() -> float:
		return _health_current

func get_health_max() -> float:
		return _health_max

func get_protection() -> float:
		return _protection_current

func get_protection_max() -> float:
		return _protection_max

func restore_health() -> void:
		var previous_health = self._health_current

		_health_current = _health_max

		after_health_change.emit(previous_health, self._health_current, self._health_max)

func restore_protection() -> void:
		var previous_protection = self._protection_current

		_protection_current = _protection_max

		after_protection_change.emit(previous_protection, self._protection_current, self._protection_max)

## Задать current И max с излучением событий (загрузка из сейва и т.п.).
func set_health(current: float, max: float) -> void:
		var previous_health = self._health_current
		_health_max = max
		_health_current = clamp(current, 0.0, max)
		after_health_change.emit(previous_health, self._health_current, self._health_max)

func set_protection(current: float, max: float) -> void:
		var previous_protection = self._protection_current
		_protection_max = max
		_protection_current = clamp(current, 0.0, max)
		after_protection_change.emit(previous_protection, self._protection_current, self._protection_max)

func _on_area_entered(area: Area2D) -> void:
		damage(area.get_parent().damage)
