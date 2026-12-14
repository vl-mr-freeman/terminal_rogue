class_name SettingsMenu extends MenuScreen

@export var bus_layout: AudioBusLayout = preload("res://assets/audio/audio_layout.tres")

@onready var master_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Master)/MasterVolume"
@onready var music_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Music)/MusicVolume"
@onready var effects_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Effects)/EffectsVolume"
@onready var vibration: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Vibration)/VibrationVolume"

func _ready() -> void:
	AudioServer.set_bus_layout(self.bus_layout)
	var load_data := SaveLoad.load_data()
	if load_data:
		master_volume.value = load_data._master_sound
		AudioServer.set_bus_volume_db(0, linear_to_db(load_data._master_sound))
		music_volume.value = load_data._music_sound
		AudioServer.set_bus_volume_db(1, linear_to_db(load_data._music_sound))
		effects_volume.value = load_data._vfx_sound
		AudioServer.set_bus_volume_db(2, linear_to_db(load_data._vfx_sound))
		vibration.value = load_data._vibration

func _on_volume_value_changed(value: float) -> void:
	SaveLoad._save_data._master_sound = value
	SaveLoad.save(SaveLoad._save_data)
	AudioServer.set_bus_volume_db(0, linear_to_db(value))

func _on_music_volume_value_changed(value: float) -> void:
	SaveLoad._save_data._music_sound = value
	SaveLoad.save(SaveLoad._save_data)
	AudioServer.set_bus_volume_db(1, linear_to_db(value))

func _on_effects_volume_value_changed(value: float) -> void:
	SaveLoad._save_data._vfx_sound = value
	SaveLoad.save(SaveLoad._save_data)
	AudioServer.set_bus_volume_db(2, linear_to_db(value))

func _on_vibration_value_changed(value: float) -> void:
	SaveLoad._save_data._vibration = value
	SaveLoad.save(SaveLoad._save_data)
	Input.vibrate_handheld(250.0 * SaveLoad._save_data._vibration, SaveLoad._save_data._vibration)
