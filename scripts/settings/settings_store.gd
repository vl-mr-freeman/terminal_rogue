extends Node

const SETTINGS_PATH := "user://settings.cfg"

var _master_volume := 1.0
var _music_volume := 1.0
var _vfx_volume := 1.0
var _vibration_strength := 1.0
var _sfx_volume := 1.0

var master_volume: float:
        get:
                return _master_volume

var music_volume: float:
        get:
                return _music_volume

var vfx_volume: float:
        get:
                return _vfx_volume

var vibration_strength: float:
        get:
                return _vibration_strength

var sfx_volume: float:
        get:
                return _sfx_volume


func _enter_tree() -> void:
        _load()
        _apply_audio()


func update_settings(
        master := -1.0, music := -1.0, vfx := -1.0, vibration := -1.0, sfx := -1.0
) -> void:
        if master >= 0.0:
                _master_volume = clampf(master, 0.0, 1.0)
        if music >= 0.0:
                _music_volume = clampf(music, 0.0, 1.0)
        if vfx >= 0.0:
                _vfx_volume = clampf(vfx, 0.0, 1.0)
        if vibration >= 0.0:
                _vibration_strength = clampf(vibration, 0.0, 1.0)
        if sfx >= 0.0:
                _sfx_volume = clampf(sfx, 0.0, 1.0)
        _save()
        _apply_audio()


func _apply_audio() -> void:
        var master := AudioServer.get_bus_index("Master")
        var music := AudioServer.get_bus_index("Music")
        var vfx := AudioServer.get_bus_index("VFX")
        var sfx := AudioServer.get_bus_index("SFX")
        if master >= 0:
                AudioServer.set_bus_volume_db(master, linear_to_db(_master_volume))
        if music >= 0:
                AudioServer.set_bus_volume_db(music, linear_to_db(_music_volume))
        if vfx >= 0:
                AudioServer.set_bus_volume_db(vfx, linear_to_db(_vfx_volume))
        if sfx >= 0:
                AudioServer.set_bus_volume_db(sfx, linear_to_db(_sfx_volume))


func _load() -> void:
        var cfg := ConfigFile.new()
        if cfg.load(SETTINGS_PATH) != OK:
                return
        _master_volume = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
        _music_volume = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
        _vfx_volume = clampf(float(cfg.get_value("audio", "vfx", 1.0)), 0.0, 1.0)
        _vibration_strength = clampf(float(cfg.get_value("haptics", "vibration", 1.0)), 0.0, 1.0)
        _sfx_volume = clampf(float(cfg.get_value("audio", "sfx", 1.0)), 0.0, 1.0)


func _save() -> void:
        var cfg := ConfigFile.new()
        cfg.set_value("audio", "master", _master_volume)
        cfg.set_value("audio", "music", _music_volume)
        cfg.set_value("audio", "vfx", _vfx_volume)
        cfg.set_value("haptics", "vibration", _vibration_strength)
        cfg.set_value("audio", "sfx", _sfx_volume)
        cfg.save(SETTINGS_PATH)
