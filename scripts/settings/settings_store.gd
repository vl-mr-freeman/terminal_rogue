extends Node

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_BACKUP_PATH := "user://settings.cfg.bak"
const SETTINGS_KEYS := ["master", "music", "vfx", "vibration", "sfx"]
const SETTINGS_MAX_BYTES := 4096

var _settings := {}
var master_volume: float:
	get:
		return _settings["master"]
var music_volume: float:
	get:
		return _settings["music"]
var vfx_volume: float:
	get:
		return _settings["vfx"]
var sfx_volume: float:
	get:
		return _settings["sfx"]
var vibration_strength: float:
	get:
		return _settings["vibration"]


func _enter_tree() -> void:
	var primary := _read_settings(SETTINGS_PATH)
	var backup := _read_settings(SETTINGS_BACKUP_PATH)
	for key in SETTINGS_KEYS:
		_settings[key] = primary.get(key, backup.get(key, 1.0))
	_apply_audio()


func _apply_audio() -> void:
	for bus in ["Master", "Music", "VFX", "SFX"]:
		var index := AudioServer.get_bus_index(bus)
		if index < 0:
			continue
		var volume: float = _settings[bus.to_lower()]
		AudioServer.set_bus_mute(index, volume == 0.0)
		AudioServer.set_bus_volume_db(index, linear_to_db(volume) if volume > 0.0 else -80.0)


func update_settings(master := -1.0, music := -1.0, vfx := -1.0, vibration := -1.0, sfx := -1.0) -> void:
	var values := [master, music, vfx, vibration, sfx]
	var should_save := false
	for index in SETTINGS_KEYS.size():
		var value: float = values[index]
		if value == -1.0:
			continue
		if _set_setting(SETTINGS_KEYS[index], value):
			should_save = true
	if should_save:
		_apply_audio()
		_save_settings()


func _set_setting(key: String, value: float) -> bool:
	if not is_finite(value) or value < 0.0 or value > 1.0:
		return false
	_settings[key] = snappedf(value, 0.1)
	return true


func _read_settings(path: String) -> Dictionary:
	var result := {}
	if not FileAccess.file_exists(path):
		return result
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > SETTINGS_MAX_BYTES:
		push_warning("Settings: cannot read " + path)
		return result
	var content := file.get_buffer(mini(file.get_length(), SETTINGS_MAX_BYTES)).get_string_from_utf8()
	var number := RegEx.new()
	number.compile("^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?$")
	var seen := {}
	var section := ""
	for line in content.split("\n"):
		var trimmed := line.strip_edges()
		if trimmed.begins_with("["):
			section = trimmed
			continue
		var parts := line.split("=", true, 1)
		var key := parts[0].strip_edges()
		if key not in SETTINGS_KEYS:
			continue
		var expected := "[haptics]" if key == "vibration" else "[audio]"
		if not section.is_empty() and section != expected:
			continue
		if seen.has(key):
			result.erase(key)
			continue
		seen[key] = true
		if parts.size() != 2:
			continue
		var literal := parts[1].strip_edges()
		if number.search(literal) == null:
			continue
		var value := literal.to_float()
		if is_finite(value) and value >= 0.0 and value <= 1.0:
			result[key] = snappedf(value, 0.1)
	return result


func _save_settings() -> void:
	var content := "[audio]\n"
	for key in ["master", "music", "vfx", "sfx"]:
		content += "%s=%.1f\n" % [key, _settings[key]]
	content += "\n[haptics]\nvibration=%.1f\n" % vibration_strength
	if not _write_settings_file(SETTINGS_PATH, content):
		return
	# Резервная копия содержит только успешно записанные проверенные значения.
	_write_settings_file(SETTINGS_BACKUP_PATH, content)


func _write_settings_file(path: String, content: String) -> bool:
	var temporary_path := path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_warning("Settings: cannot open temporary file for " + path)
		return false
	file.store_string(content)
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		push_warning("Settings: write failed for " + path)
		return false
	if _read_settings(temporary_path) != _settings:
		push_warning("Settings: verification failed for " + path)
		return false
	var error := DirAccess.rename_absolute(temporary_path, path)
	if error != OK:
		push_warning("Settings: replace failed for " + path + " (" + error_string(error) + ")")
		return false
	return true
