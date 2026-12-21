class_name SettingsMenu extends MenuScreen
const COLOR_NICK_GREEN := Color(0.537255, 0.8, 0.537255)
const COLOR_NICK_WHITE := Color(1.0, 1.0, 1.0)

@export var bus_layout: AudioBusLayout
@onready var master_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Master)/MasterVolume"
@onready var music_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Music)/MusicVolume"
@onready var effects_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Effects)/EffectsVolume"
@onready var vibration: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Vibration)/VibrationVolume"
@onready var sfx_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (SFX)/SfxVolume"
@onready
var nickname_edit: LineEdit = $"CanvasLayer/VBoxContainer/HBoxContainer (Nickname)/NicknameFrame/NicknameEdit"


func _ready() -> void:
	super._ready()
	assert(bus_layout != null, "SettingsMenu: bus_layout is not assigned in the editor")
	AudioServer.set_bus_layout(self.bus_layout)
	master_volume.value = Settings.master_volume
	AudioServer.set_bus_volume_db(0, linear_to_db(master_volume.value))
	music_volume.value = Settings.music_volume
	AudioServer.set_bus_volume_db(1, linear_to_db(music_volume.value))
	effects_volume.value = Settings.vfx_volume
	AudioServer.set_bus_volume_db(2, linear_to_db(effects_volume.value))
	sfx_volume.value = Settings.sfx_volume
	AudioServer.set_bus_volume_db(3, linear_to_db(sfx_volume.value))
	vibration.value = Settings.vibration_strength
	nickname_edit.text = LeaderboardClient.player_name
	LeaderboardClient.name_received.connect(_on_name_received)
	_setup_nickname_colors()


func _setup_nickname_colors() -> void:
	nickname_edit.add_theme_color_override("font_color", COLOR_NICK_GREEN)
	nickname_edit.add_theme_color_override("font_selected_color", COLOR_NICK_WHITE)
	nickname_edit.focus_entered.connect(_on_nickname_focus_entered)
	nickname_edit.focus_exited.connect(_on_nickname_focus_exited)
	nickname_edit.text_submitted.connect(_on_nickname_text_submitted)


func _on_name_received(_name: String) -> void:
	if not nickname_edit.has_focus():
		nickname_edit.text = LeaderboardClient.player_name


func _on_nickname_focus_entered() -> void:
	nickname_edit.add_theme_color_override("font_color", COLOR_NICK_WHITE)


func _on_nickname_text_changed(new_text: String) -> void:
	nickname_edit.add_theme_color_override("font_color", COLOR_NICK_WHITE)
	LeaderboardClient.player_name = new_text


func _on_nickname_text_submitted(_new_text: String) -> void:
	_commit_nickname()


func _on_nickname_focus_exited() -> void:
	_commit_nickname()


func _commit_nickname() -> void:
	LeaderboardClient.player_name = nickname_edit.text
	nickname_edit.text = LeaderboardClient.player_name
	nickname_edit.add_theme_color_override("font_color", COLOR_NICK_GREEN)


func _on_volume_value_changed(value: float) -> void:
	Settings.update_settings(value)
	AudioServer.set_bus_volume_db(0, linear_to_db(value))


func _on_music_volume_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, value)
	AudioServer.set_bus_volume_db(1, linear_to_db(value))


func _on_effects_volume_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, -1.0, value)
	AudioServer.set_bus_volume_db(2, linear_to_db(value))


func _on_sfx_volume_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, -1.0, -1.0, -1.0, value)
	AudioServer.set_bus_volume_db(3, linear_to_db(value))


func _on_vibration_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, -1.0, -1.0, value)
	Haptics.vibrate(250.0)
