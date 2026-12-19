class_name ActorHealth
extends Area2D
## Здоровье и броня актёра. Полностью инкапсулировано: состояние меняется
## только через публичный API этого класса (свойства и методы), наружу —
## только сигналы. Никаких «get_health() и дальше проверка у вызывающего»,
## никаких прямых обращений к внутренним полям извне.
##
## Свойства (геттеры/сеттеры):
##   health / health_max          — текущее и максимальное здоровье;
##   protection / protection_max  — текущая и максимальная броня.
## Запись в свойство — легальный способ изменить показатель (сейв и т.п.),
## оно само клампится и излучает событие. Внутренние методы (damage/heal)
## пишут в приватные поля напрямую, чтобы не дублировать излучение.
##
## Сигналы:
##   damaged(amount, protection_absorbed) — получен урон: amount — входящий
##                                         урон целиком,
##                                         protection_absorbed — сколько из него
##                                         съела броня (щит); разность дошла до
##                                         здоровья. Так подписчик отличает «урон
##                                         по щиту» от «урона по здоровью».
##   healed(health, protection)        — фактически восстановлено
##   health_changed(current, max)      — HP поменялось (в любую сторону)
##   protection_changed(current, max)  — броня поменялось
##   died(source, allow_chain)         — актёр умер (ровно один раз)
##   killed(target, allow_chain)       — этот актёр убил кого-то
##
## Кто наносит урон: любой DamageSource (пуля, граната, ловушка) сам находит
## ActorHealth при пересечении и вызывает damage(). Этот узел — «хиртбокс»,
## он никого не детектит и ничего не вычисляет о внешнем мире.

signal damaged(amount: float, protection_absorbed: float)
signal healed(health_amount: float, protection_amount: float)
signal health_changed(current: float, max: float)
signal protection_changed(current: float, max: float)
signal died(source: ActorHealth, allow_chain: bool)
signal killed(target: ActorHealth, allow_chain: bool)

@export_range(0.0, 1000.0, 1.0) var health_max: float = 100.0:
        get: return _health_max
        set(value): _set_health_max(value)

@export_range(0.0, 1000.0, 1.0) var protection_max: float = 100.0:
        get: return _protection_max
        set(value): _set_protection_max(value)

var health: float:
        get: return _health_current
        set(value): _set_health(value)

var protection: float:
        get: return _protection_current
        set(value): _set_protection(value)

## Множители урона — меняются через set_*_multiplier (пассивки и т.п.).
var _outgoing_multiplier := 1.0
var _incoming_multiplier := 1.0

var _health_max := 100.0
var _protection_max := 100.0
var _health_current := 0.0
var _protection_current := 0.0


func _ready() -> void:
        # К моменту _ready все @export-значения из сцены уже применены:
        # стартуем с полными health/protection и синхронизируем подписчиков.
        _health_current = _health_max
        _protection_current = _protection_max
        health_changed.emit(_health_current, _health_max)
        protection_changed.emit(_protection_current, _protection_max)


func damage(amount: float, source: ActorHealth = null, minimum_hp := 0.0, allow_chain := true) -> void:
        if is_dead():
                return
        if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
                source = null
        if source:
                amount *= source._outgoing_multiplier
        amount *= _incoming_multiplier

        var previous_health := _health_current
        var previous_protection := _protection_current
        var absorbed: float = minf(amount, _protection_current)
        _protection_current -= absorbed
        _health_current = maxf(minf(minimum_hp, _health_current), _health_current - (amount - absorbed))

        if previous_health != _health_current:
                health_changed.emit(_health_current, _health_max)
        if previous_protection != _protection_current:
                protection_changed.emit(_protection_current, _protection_max)
        damaged.emit(amount, absorbed)

        if is_dead():
                died.emit(source, allow_chain)
                if is_instance_valid(source):
                        source.killed.emit(self, allow_chain)


func heal(health_amount: float, protection_amount: float = 0.0) -> void:
        if health_amount <= 0.0 and protection_amount <= 0.0:
                return
        var previous_health := _health_current
        var previous_protection := _protection_current

        _health_current = minf(_health_max, _health_current + health_amount)
        _protection_current = minf(_protection_max, _protection_current + protection_amount)

        var health_gain := _health_current - previous_health
        var protection_gain := _protection_current - previous_protection
        if health_gain > 0.0:
                health_changed.emit(_health_current, _health_max)
        if protection_gain > 0.0:
                protection_changed.emit(_protection_current, _protection_max)
        if health_gain > 0.0 or protection_gain > 0.0:
                healed.emit(health_gain, protection_gain)


func is_dead() -> bool:
        return _health_current <= 0.0


func is_protected() -> bool:
        return _protection_current > 0.0


func restore_health() -> void:
        health = _health_max


func restore_protection() -> void:
        protection = _protection_max


func get_outgoing_multiplier() -> float:
        return _outgoing_multiplier


func set_outgoing_multiplier(value: float) -> void:
        _outgoing_multiplier = value


func set_incoming_multiplier(value: float) -> void:
        _incoming_multiplier = value


# ════════════ сеттеры свойств ════════════

## Запись health_max подрезает текущее здоровье и сообщает подписчикам.
## Пока узел вне дерева (загрузка сцены), излучения нет.
func _set_health_max(value: float) -> void:
        _health_max = maxf(value, 0.0)
        if is_inside_tree():
                _health_current = clampf(_health_current, 0.0, _health_max)
                health_changed.emit(_health_current, _health_max)


func _set_protection_max(value: float) -> void:
        _protection_max = maxf(value, 0.0)
        if is_inside_tree():
                _protection_current = clampf(_protection_current, 0.0, _protection_max)
                protection_changed.emit(_protection_current, _protection_max)


func _set_health(value: float) -> void:
        var previous := _health_current
        _health_current = clampf(value, 0.0, _health_max)
        if is_inside_tree() and not is_equal_approx(previous, _health_current):
                health_changed.emit(_health_current, _health_max)


func _set_protection(value: float) -> void:
        var previous := _protection_current
        _protection_current = clampf(value, 0.0, _protection_max)
        if is_inside_tree() and not is_equal_approx(previous, _protection_current):
                protection_changed.emit(_protection_current, _protection_max)
