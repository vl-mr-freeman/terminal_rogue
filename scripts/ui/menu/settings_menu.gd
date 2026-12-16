class_name SettingsMenu extends MenuScreen

@export var bus_layout: AudioBusLayout = preload("res://assets/audio/audio_layout.tres")

@onready var master_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Master)/MasterVolume"
@onready var music_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Music)/MusicVolume"
@onready var effects_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Effects)/EffectsVolume"
@onready var vibration: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Vibration)/VibrationVolume"

func _ready() -> void:
        super._ready()
        AudioServer.set_bus_layout(self.bus_layout)
        var load_data := SaveLoad.load_data()
        if load_data:
                master_volume.value = SaveLoad.get_master_volume()
                AudioServer.set_bus_volume_db(0, linear_to_db(master_volume.value))
                music_volume.value = SaveLoad.get_music_volume()
                AudioServer.set_bus_volume_db(1, linear_to_db(music_volume.value))
                effects_volume.value = SaveLoad.get_vfx_volume()
                AudioServer.set_bus_volume_db(2, linear_to_db(effects_volume.value))
                vibration.value = SaveLoad.get_vibration_strength()

func _on_volume_value_changed(value: float) -> void:
        SaveLoad.update_settings(value)
        AudioServer.set_bus_volume_db(0, linear_to_db(value))

func _on_music_volume_value_changed(value: float) -> void:
        SaveLoad.update_settings(-1.0, value)
        AudioServer.set_bus_volume_db(1, linear_to_db(value))

func _on_effects_volume_value_changed(value: float) -> void:
        SaveLoad.update_settings(-1.0, -1.0, value)
        AudioServer.set_bus_volume_db(2, linear_to_db(value))

func _on_vibration_value_changed(value: float) -> void:
        SaveLoad.update_settings(-1.0, -1.0, -1.0, value)
        Input.vibrate_handheld(250.0 * value, value)
