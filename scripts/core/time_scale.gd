extends Node
## ГЛОБАЛЬНЫЙ МЕНЕДЖЕР ВРЕМЕНИ ИГРЫ (autoload TimeScale).
##
## Единственное место, которое трогает Engine.time_scale. Любая система
## (пауза, slow-mo эффекты, ускорения) обращается сюда, а не к движку напрямую.
##
## Главное отличие от мгновенной установки Engine.time_scale: значение НЕ
## прыгает, а плавно переезжает от текущего к целевому за duration секунд.
## Переход считается по РЕАЛЬНОМУ времени, поэтому замедление к нулю
## корректно доезжает до 0 (обычный Tween при time_scale -> 0 замирает
## и никогда не завершается).
##
## Примеры:
##   TimeScale.change_scale(0.0)        # плавная пауза (1 -> 0 за 0.35 с)
##   TimeScale.change_scale(1.0)        # плавное возобновление
##   TimeScale.change_scale(0.3, 0.6)   # slow-mo до 30% скорости
##   TimeScale.pause() / TimeScale.resume()
##   TimeScale.set_instant(0.0)         # без анимации (инициализация)
##
## Сигналы (на них подписываются системы, которые должны знать о времени):
##   scale_changed(value)          — каждый кадр во время перехода
##   transition_finished(value)    — целевое значение достигнуто
##   froze                         — время полностью остановлено (0.0)
##   thawed                        — время вернулось к полной скорости (1.0)

signal scale_changed(value: float)
signal transition_finished(value: float)
signal froze
signal thawed

## Длительность перехода по умолчанию (в РЕАЛЬНЫХ секундах).
const DEFAULT_DURATION := 0.35
const EPSILON := 0.0005

## Куда движемся (целевое значение).
var target: float = 1.0

var _from: float = 1.0
var _elapsed: float = 0.0
var _duration: float = 0.0
var _transitioning := false


func _ready() -> void:
        # Автoload живёт вне сцены и должен тикать при любой паузе.
        process_mode = Node.PROCESS_MODE_ALWAYS
        Engine.time_scale = 1.0


func _process(_delta: float) -> void:
        if not _transitioning:
                return
        # Важно: delta из аргумента масштабирована Engine.time_scale и при
        # остановке времени стала бы нулевой — берём реальное время.
        _elapsed += RealTime.delta(self)
        var t := clampf(_elapsed / maxf(_duration, EPSILON), 0.0, 1.0)
        var eased := t * t * (3.0 - 2.0 * t)  # smoothstep — мягкий старт/финиш
        var value := lerpf(_from, target, eased)
        if target <= 0.0 and value < EPSILON:
                value = 0.0  # точно останавливаемся, не виснем на 0.0001
        Engine.time_scale = value
        scale_changed.emit(value)
        if t >= 1.0:
                _transitioning = false
                transition_finished.emit(target)
                if target <= 0.0:
                        froze.emit()
                elif target >= 1.0:
                        thawed.emit()


## Плавно перевести Engine.time_scale от ТЕКУЩЕГО значения к value за
## duration реальных секунд. Повторный вызов в середине перехода просто
## перенацеливает его (берётся текущее масштабированное значение).
func change_scale(value: float, duration: float = DEFAULT_DURATION) -> void:
        value = maxf(value, 0.0)
        _from = Engine.time_scale
        target = value
        _duration = maxf(duration, 0.0)
        _elapsed = 0.0

        if is_equal_approx(_from, value) or _duration <= 0.0:
                # Цель уже достигнута (или анимация не нужна) — мгновенно.
                _transitioning = false
                Engine.time_scale = value
                scale_changed.emit(value)
                transition_finished.emit(value)
                if value <= 0.0:
                        froze.emit()
                elif value >= 1.0:
                        thawed.emit()
                return

        _transitioning = true


## Полная остановка времени (плавная пауза).
func pause(duration: float = DEFAULT_DURATION) -> void:
        change_scale(0.0, duration)


## Возврат к нормальной скорости.
func resume(duration: float = DEFAULT_DURATION) -> void:
        change_scale(1.0, duration)


## Установить значение без анимации (инициализация, смена сцены).
func set_instant(value: float) -> void:
        change_scale(value, 0.0)


## Идёт ли сейчас переход.
func is_transitioning() -> bool:
        return _transitioning
