class_name SettingsMenu extends MenuScreen
const COLOR_NICK_GREEN := Color(0.537255, 0.8, 0.537255)
const COLOR_NICK_WHITE := Color(1.0, 1.0, 1.0)

@export var bus_layout: AudioBusLayout
@onready var master_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Master)/MasterVolume"
@onready var music_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Music)/MusicVolume"
@onready var effects_volume: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Effects)/EffectsVolume"
@onready var vibration: HSlider = $"CanvasLayer/VBoxContainer/HBoxContainer (Vibration)/VibrationVolume"
@onready
var nickname_edit: LineEdit = $"CanvasLayer/VBoxContainer/HBoxContainer (Nickname)/NicknameFrame/NicknameEdit"


func _ready() -> void:
	super._ready()
	assert(bus_layout != null, "SettingsMenu: bus_layout is not assigned in the editor")
	AudioServer.set_bus_layout(self.bus_layout)
	master_volume.set_value_no_signal(Settings.master_volume)
	_apply_volume(0, master_volume.value)
	music_volume.set_value_no_signal(Settings.music_volume)
	_apply_volume(1, music_volume.value)
	effects_volume.set_value_no_signal(Settings.vfx_volume)
	_apply_volume(2, effects_volume.value)
	vibration.set_value_no_signal(Settings.vibration_strength)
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
	_apply_volume(0, value)


func _on_music_volume_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, value)
	_apply_volume(1, value)


func _on_effects_volume_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, -1.0, value)
	_apply_volume(2, value)


func _on_vibration_value_changed(value: float) -> void:
	Settings.update_settings(-1.0, -1.0, -1.0, value)
	Haptics.vibrate(250.0)

func _apply_volume(bus: int, value: float) -> void:
	AudioServer.set_bus_mute(bus, value == 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(value) if value > 0.0 else -80.0)
