extends Node

signal scale_changed(value: float)

signal froze

signal thawed
const DEFAULT_DURATION := 0.35
const EPSILON := 0.0005

var target: float = 1.0
var time_scale: float:
        get:
                return Engine.time_scale
        set(value):
                _change_scale(value, 0.0)
var _from: float = 1.0
var _elapsed: float = 0.0
var _duration: float = 0.0


func _ready() -> void:
        process_mode = Node.PROCESS_MODE_ALWAYS
        Engine.time_scale = 1.0


func _process(_delta: float) -> void:
        _elapsed += RealTime.delta(self)
        var t := clampf(_elapsed / maxf(_duration, EPSILON), 0.0, 1.0)
        var eased := t * t * (3.0 - 2.0 * t)
        var value := lerpf(_from, target, eased)
        if target <= 0.0 and value < EPSILON:
                value = 0.0
        Engine.time_scale = value
        scale_changed.emit(value)
        if t >= 1.0:
                if target <= 0.0:
                        froze.emit()
                elif target >= 1.0:
                        thawed.emit()


func _change_scale(value: float, duration: float = DEFAULT_DURATION) -> void:
        value = maxf(value, 0.0)
        _from = Engine.time_scale
        target = value
        _duration = maxf(duration, 0.0)
        _elapsed = 0.0
        if is_equal_approx(_from, value) or _duration <= 0.0:
                Engine.time_scale = value
                scale_changed.emit(value)
                if value <= 0.0:
                        froze.emit()
                elif value >= 1.0:
                        thawed.emit()
                return


func pause(duration: float = DEFAULT_DURATION) -> void:
        _change_scale(0.0, duration)


func resume(duration: float = DEFAULT_DURATION) -> void:
        _change_scale(1.0, duration)
