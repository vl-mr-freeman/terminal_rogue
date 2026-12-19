class_name Shake
extends Camera2D
## Тряска камеры. Скрипт висит прямо на Camera2D — отдельный узел-посредник
## с @export shakable больше не нужен.
##
## Тряска идёт через шум FastNoiseLite; по окончании offset гарантированно
## возвращается в ноль (раньше камера залипала со смещением).

@export_range(0.0, 60.0, 0.5) var decay_duration := 1.0

@onready var _shake_noise := FastNoiseLite.new()

var _tween: Tween


func shake(intensity: float = 1.0, duration: float = -1.0) -> void:
                if duration < 0.0:
                                duration = decay_duration
                if _tween and _tween.is_valid():
                                _tween.kill()
                _tween = create_tween()
                _tween.tween_method(_set_shake, maxf(intensity, 1.0), 0.0, duration) \
                                .set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
                _tween.tween_callback(_reset_offset)


## Реакция на урон актёра (соединяется сценой: ActorHealth.damaged → on_damaged).
func on_damaged(amount: float, _protection_absorbed: float) -> void:
                shake(amount / 2.0)


func _set_shake(intensity: float) -> void:
                var offset_value := _shake_noise.get_noise_1d(randi()) * intensity
                offset.x = offset_value
                offset.y = offset_value


func _reset_offset() -> void:
                offset.x = 0.0
                offset.y = 0.0
