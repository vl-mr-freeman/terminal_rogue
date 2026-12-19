class_name ShieldView
extends GlitchEffector
## Вид щита: база и спайки — от брони актёра (ActorHealth.protection),
## видимость — «щит есть ровно тогда, когда есть броня». Пробитие щита
## (броня ушла в ноль именно сейчас) озвучивается потоком break_sound.
##
## Соединяется сценой ([connection]):
##   ActorHealth.protection_changed → on_protection_changed
##   ActorHealth.damaged            → spike_from_damage (нормировка по броне)
##   ActorHealth.healed             → spike_from_heal
##   PassiveAbility.shield_restored → on_shield_restored (игрок)
##
## Стартовое состояние берётся у ActorHealth прямо в _ready — отдельная
## первичная синхронизация не нужна.

## Звук пробития щита (броня ушла в ноль из положительного значения).
@export var break_sound: AudioStream

@export_range(0.5, 1.5, 0.01) var break_pitch_min := 0.95
@export_range(0.5, 1.5, 0.01) var break_pitch_max := 1.05

var _protection_previous := 0.0


func _ready() -> void:
	super()
	var health := _get_health()
	if health:
		_protection_previous = health.protection
		set_baseline(health.protection / maxf(health.protection_max, 0.001))
		if not health.is_protected():
			hide()


func on_protection_changed(current: float, max: float) -> void:
	set_baseline(current / maxf(max, 0.001))
	# Щит виден ровно тогда, когда есть броня.
	if current > 0.0 and _protection_previous <= 0.0:
		show_and_appear()
	elif current <= 0.0 and _protection_previous > 0.0:
		disappear()
		# Броня кончилась ИМЕННО сейчас: звук пробития щита.
		if break_sound:
			Sfx.play_at(break_sound, global_position,
					Vector2(break_pitch_min, break_pitch_max))
	_protection_previous = current


## Щит восстановлен пассивкой (сигнал без payload) — просто проявить.
func on_shield_restored() -> void:
	show_and_appear()


## Спайки щита нормируются по максимуму брони, а не здоровья.
func _reference_max() -> float:
	var health := _get_health()
	return maxf(health.protection_max, 0.001) if health else 1.0


## Хил брони тоже всплеск — по восстановленной броне.
func spike_from_heal(_health_amount: float, protection_amount: float) -> void:
	spike(protection_amount / _reference_max())
