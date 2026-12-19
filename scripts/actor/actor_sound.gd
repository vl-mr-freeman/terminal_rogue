class_name ActorSound
extends Node2D
## Звуковые события актёра. Потоки задаются В СЦЕНЕ (экспорт-свойства узла) —
## менять путь до файла не требует правки кода. Воспроизведение позиционное
## через autoload Sfx.play_at(): плеер живёт в текущей сцене, никаких
## AudioStreamPlayer2D внутри актёра.
##
## Соединяется сценой ([connection]):
##   ActorHealth.damaged      → on_damaged
##   ActorHealth.healed       → on_healed
##   ActorHealth.died         → on_died
##   ActorAbility.activated   → on_ability_activated
## Звук рождения (spawn_sound) играет сам в _ready.

@export_group("Streams")
## Рождение актёра (материализация врага). Пусто — не играет.
@export var spawn_sound: AudioStream
## Смерть актёра. Пусто — не играет.
@export var death_sound: AudioStream
## Урон, целиком вставший в броню (щит).
@export var hurt_shield_sound: AudioStream
## Урон, дошедший до здоровья.
@export var hurt_health_sound: AudioStream
## Восстановление здоровья/брони.
@export var heal_sound: AudioStream
## Активация способности.
@export var ability_sound: AudioStream

@export_group("Feedback")
## Вибрация при уроне (глобальный отклик устройства, у врагов выключена).
@export var vibrate_on_damage := false
## Разброс питча: урон.
@export var hurt_pitch := Vector2(0.9, 1.1)
## Разброс питча: хил / способность / смерть.
@export var fx_pitch := Vector2(0.75, 1.25)


func _ready() -> void:
	if spawn_sound:
		Sfx.play_at(spawn_sound, global_position, Vector2(0.95, 1.05))


func on_damaged(amount: float, protection_absorbed: float) -> void:
	# Звук зависит от того, КУДА пришёл удар: разность входящего урона
	# и поглощённой щитом части дошла до здоровья — иначе урон встал в броню.
	if amount - protection_absorbed > 0.001 and hurt_health_sound:
		Sfx.play_at(hurt_health_sound, global_position, hurt_pitch)
	elif protection_absorbed > 0.0 and hurt_shield_sound:
		Sfx.play_at(hurt_shield_sound, global_position, hurt_pitch)

	if vibrate_on_damage:
		Input.vibrate_handheld(
			amount * 100.0 * SaveLoad.get_vibration_strength(),
			(amount / 2.0) * SaveLoad.get_vibration_strength()
		)


func on_healed(_health_amount: float, _protection_amount: float) -> void:
	if heal_sound:
		Sfx.play_at(heal_sound, global_position, fx_pitch)


func on_ability_activated() -> void:
	if ability_sound:
		Sfx.play_at(ability_sound, global_position, fx_pitch)


func on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	if death_sound:
		Sfx.play_at(death_sound, global_position, fx_pitch)
