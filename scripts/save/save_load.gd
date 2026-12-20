extends Node

const SAVE_GAME_PATH := "user://save_load.tres"
const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_BACKUP_PATH := "user://settings.cfg.bak"
const SETTINGS_KEYS := ["master", "music", "vfx", "vibration"]
const SETTINGS_MAX_BYTES := 4096

var _save_data := SaveData.new()
var _settings: Dictionary = {"master": 1.0, "music": 1.0, "vfx": 1.0, "vibration": 1.0}


func _ready() -> void:
		if not FileAccess.file_exists(SETTINGS_PATH) and not FileAccess.file_exists(SETTINGS_BACKUP_PATH):
				# Перенос только при отсутствии обоих файлов, до первого применения настроек.
				var legacy := load_data()
				if legacy != null:
						_set_setting("master", legacy._master_sound)
						_set_setting("music", legacy._music_sound)
						_set_setting("vfx", legacy._vfx_sound)
						_set_setting("vibration", legacy._vibration)
				_save_settings()
				return
		# Корректные поля основного файла имеют приоритет над резервными.
		_settings.merge(_read_settings(SETTINGS_BACKUP_PATH), true)
		_settings.merge(_read_settings(SETTINGS_PATH), true)

func save(save_data: SaveData) -> void:
		ResourceSaver.save(save_data, SAVE_GAME_PATH)
		_save_data = save_data

func load_data() -> SaveData:
		if ResourceLoader.exists(SAVE_GAME_PATH):
				var loaded := ResourceLoader.load(SAVE_GAME_PATH) as SaveData
				if loaded != null:
						_save_data = loaded.duplicate(true) as SaveData
						return _save_data
		return null

func delete() -> void:
		var dir = DirAccess.open("user://")
		dir.remove(SAVE_GAME_PATH)
		_save_data = SaveData.new()

func get_vibration_strength() -> float:
		return _settings["vibration"]

func get_master_volume() -> float:
		return _settings["master"]

func get_music_volume() -> float:
		return _settings["music"]

func get_vfx_volume() -> float:
		return _settings["vfx"]

## Частичное обновление настроек (-1.0 = не менять) с немедленным сохранением.
func update_settings(master := -1.0, music := -1.0, vfx := -1.0, vibration := -1.0) -> void:
		var values := [master, music, vfx, vibration]
		var should_save := false
		for index in SETTINGS_KEYS.size():
				var value: float = values[index]
				if value == -1.0:
						continue
				if _set_setting(SETTINGS_KEYS[index], value):
						should_save = true
		if should_save:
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
		for line in content.split("\n"):
				var parts := line.split("=", true, 1)
				var key := parts[0].strip_edges()
				if key not in SETTINGS_KEYS:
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
		var content := ""
		for key in SETTINGS_KEYS:
				content += "%s=%.1f\n" % [key, _settings[key]]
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
		var error := DirAccess.rename_absolute(temporary_path, path)
		if error != OK:
				push_warning("Settings: replace failed for " + path + " (" + error_string(error) + ")")
				return false
		return true
