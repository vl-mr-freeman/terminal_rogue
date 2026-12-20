class_name SettingsMenu extends MenuScreen

## Цвета ника: зелёный — «введён и сохранён», белый — «редактируется
## (в фокусе / набирается / выделен)».
const COLOR_NICK_GREEN := Color(0.537255, 0.8, 0.537255)
const COLOR_NICK_WHITE := Color(1.0, 1.0, 1.0)

@export var bus_layout: AudioBusLayout = preload("res://assets/audio/audio_layout.tres")

@onready var master_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Master)/MasterVolume"
@onready var music_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Music)/MusicVolume"
@onready var effects_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Effects)/EffectsVolume"
@onready var vibration: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Vibration)/VibrationVolume"
@onready var nickname_edit: LineEdit = $"CanvasLayer/VBoxContainer/HBoxContainer (Nickname)/NicknameFrame/NicknameEdit"

func _ready() -> void:
                super._ready()
                AudioServer.set_bus_layout(self.bus_layout)
                master_volume.set_value_no_signal(SaveLoad.get_master_volume())
                music_volume.set_value_no_signal(SaveLoad.get_music_volume())
                effects_volume.set_value_no_signal(SaveLoad.get_vfx_volume())
                vibration.set_value_no_signal(SaveLoad.get_vibration_strength())
                _apply_volume(0, master_volume.value)
                _apply_volume(1, music_volume.value)
                _apply_volume(2, effects_volume.value)
                # Ник показываем СРАЗУ: если игрок его не менял — дефолтный
                # сгенерированный (PlayerXXXX). device_id при смене ника не меняется:
                # это просто удобное отображение для других игроков.
                nickname_edit.text = LeaderboardClient.player_name
                _setup_nickname_colors()

## Поведение цвета NicknameEdit:
##  - по умолчанию и после подтверждения ника — ЗЕЛЁНЫЙ;
##  - пока поле в фокусе (игрок редактирует/выделяет текст) — БЕЛЫЙ;
##  - text_submitted (Enter) или уход фокуса — ник фиксируется, снова зелёный.
func _setup_nickname_colors() -> void:
                nickname_edit.add_theme_color_override("font_color", COLOR_NICK_GREEN)
                nickname_edit.add_theme_color_override("font_selected_color", COLOR_NICK_WHITE)
                nickname_edit.focus_entered.connect(_on_nickname_focus_entered)
                nickname_edit.focus_exited.connect(_on_nickname_focus_exited)
                nickname_edit.text_submitted.connect(_on_nickname_text_submitted)

func _on_nickname_focus_entered() -> void:
                nickname_edit.add_theme_color_override("font_color", COLOR_NICK_WHITE)

func _on_nickname_text_changed(new_text: String) -> void:
                nickname_edit.add_theme_color_override("font_color", COLOR_NICK_WHITE)
                LeaderboardClient.set_player_name(new_text)

func _on_nickname_text_submitted(_new_text: String) -> void:
                _commit_nickname()

func _on_nickname_focus_exited() -> void:
                _commit_nickname()

## Зафиксировать ник: нормализуем (пустой → PlayerXXXX), возвращаем
## нормализованный текст в поле и красим зелёным.
func _commit_nickname() -> void:
                LeaderboardClient.set_player_name(nickname_edit.text)
                nickname_edit.text = LeaderboardClient.player_name
                nickname_edit.add_theme_color_override("font_color", COLOR_NICK_GREEN)

func _apply_volume(bus: int, value: float) -> void:
                AudioServer.set_bus_volume_db(bus, linear_to_db(value) if value > 0.0 else -80.0)
                AudioServer.set_bus_mute(bus, value == 0.0)


func _on_volume_value_changed(value: float) -> void:
                SaveLoad.update_settings(value)
                master_volume.set_value_no_signal(SaveLoad.get_master_volume())
                _apply_volume(0, master_volume.value)

func _on_music_volume_value_changed(value: float) -> void:
                SaveLoad.update_settings(-1.0, value)
                music_volume.set_value_no_signal(SaveLoad.get_music_volume())
                _apply_volume(1, music_volume.value)

func _on_effects_volume_value_changed(value: float) -> void:
                SaveLoad.update_settings(-1.0, -1.0, value)
                effects_volume.set_value_no_signal(SaveLoad.get_vfx_volume())
                _apply_volume(2, effects_volume.value)

func _on_vibration_value_changed(value: float) -> void:
                SaveLoad.update_settings(-1.0, -1.0, -1.0, value)
                Input.vibrate_handheld(250.0 * value, value)
