extends Node

const SETTINGS_PATH := "user://settings.cfg"

var _master_volume := 1.0
var _music_volume := 1.0
var _vfx_volume := 1.0
var _vibration_strength := 1.0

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


func _enter_tree() -> void:
        _load()


func update_settings(master := -1.0, music := -1.0, vfx := -1.0, vibration := -1.0) -> void:
        if master >= 0.0:
                _master_volume = clampf(master, 0.0, 1.0)
        if music >= 0.0:
                _music_volume = clampf(music, 0.0, 1.0)
        if vfx >= 0.0:
                _vfx_volume = clampf(vfx, 0.0, 1.0)
        if vibration >= 0.0:
                _vibration_strength = clampf(vibration, 0.0, 1.0)
        _save()


func _load() -> void:
        var cfg := ConfigFile.new()
        if cfg.load(SETTINGS_PATH) != OK:
                return
        _master_volume = clampf(float(cfg.get_value("audio", "master", 1.0)), 0.0, 1.0)
        _music_volume = clampf(float(cfg.get_value("audio", "music", 1.0)), 0.0, 1.0)
        _vfx_volume = clampf(float(cfg.get_value("audio", "vfx", 1.0)), 0.0, 1.0)
        _vibration_strength = clampf(float(cfg.get_value("haptics", "vibration", 1.0)), 0.0, 1.0)


func _save() -> void:
        var cfg := ConfigFile.new()
        cfg.set_value("audio", "master", _master_volume)
        cfg.set_value("audio", "music", _music_volume)
        cfg.set_value("audio", "vfx", _vfx_volume)
        cfg.set_value("haptics", "vibration", _vibration_strength)
        cfg.save(SETTINGS_PATH)
