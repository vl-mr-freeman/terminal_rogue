extends Node

const SAVE_GAME_PATH := "user://save_load.tres"

var _save_data := SaveData.new()

func save(save_data: SaveData) -> void:
		ResourceSaver.save(save_data, SAVE_GAME_PATH)
		_save_data = save_data

func load_data() -> SaveData:
		if ResourceLoader.exists(SAVE_GAME_PATH):
				_save_data = ResourceLoader.load(SAVE_GAME_PATH).duplicate(true)
				return _save_data
		return null

func delete() -> void:
		var dir = DirAccess.open("user://")
		dir.remove(SAVE_GAME_PATH)
		_save_data = SaveData.new()

func get_vibration_strength() -> float:
		return _save_data._vibration

func get_master_volume() -> float:
		return _save_data._master_sound

func get_music_volume() -> float:
		return _save_data._music_sound

func get_vfx_volume() -> float:
		return _save_data._vfx_sound

## Частичное обновление настроек (-1.0 = не менять) с немедленным сохранением.
func update_settings(master := -1.0, music := -1.0, vfx := -1.0, vibration := -1.0) -> void:
		if master >= 0.0:
				_save_data._master_sound = master
		if music >= 0.0:
				_save_data._music_sound = music
		if vfx >= 0.0:
				_save_data._vfx_sound = vfx
		if vibration >= 0.0:
				_save_data._vibration = vibration
		save(_save_data)
