class_name SettingsMenu extends MenuScreen
const COLOR_NICK_GREEN := Color(0.537255, 0.8, 0.537255)
const COLOR_NICK_WHITE := Color(1.0, 1.0, 1.0)

@onready var master_volume: HSlider = $"PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/VBoxContainer (Volume)/HBoxContainer (Master)/MasterVolume"
@onready var music_volume: HSlider = $"PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/VBoxContainer (Volume)/HBoxContainer (Music)/MusicVolume"
@onready var effects_volume: HSlider = $"PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/VBoxContainer (Volume)/HBoxContainer (Effects)/EffectsVolume"
@onready var vibration: HSlider = $"PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/VBoxContainer (Volume)/HBoxContainer (Vibration)/VibrationVolume"
@onready var sfx_volume: HSlider = $"PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/VBoxContainer (Volume)/HBoxContainer (SFX)/SfxVolume"
@onready var nickname_edit: LineEdit = $"PanelContainer/MarginContainer/VBoxContainer/ScrollContainer/VBoxContainer (Volume)/LineEdit (Nickname)"


func _ready() -> void:
		super._ready()
		master_volume.set_value_no_signal(Settings.master_volume)
		music_volume.set_value_no_signal(Settings.music_volume)
		effects_volume.set_value_no_signal(Settings.vfx_volume)
		sfx_volume.set_value_no_signal(Settings.sfx_volume)
		vibration.set_value_no_signal(Settings.vibration_strength)
		nickname_edit.text = LeaderboardClient.player_name
		LeaderboardClient.name_received.connect(_on_name_received)
		_setup_nickname_colors()


func _setup_nickname_colors() -> void:
		nickname_edit.focus_exited.connect(_on_nickname_focus_exited)
		nickname_edit.text_submitted.connect(_on_nickname_text_submitted)


func _on_name_received(_name: String) -> void:
		if not nickname_edit.has_focus():
				nickname_edit.text = LeaderboardClient.player_name


func _on_nickname_text_changed(new_text: String) -> void:
		LeaderboardClient.player_name = new_text


func _on_nickname_text_submitted(_new_text: String) -> void:
		_commit_nickname()


func _on_nickname_focus_exited() -> void:
		_commit_nickname()


func _commit_nickname() -> void:
		LeaderboardClient.player_name = nickname_edit.text
		nickname_edit.text = LeaderboardClient.player_name

func _on_volume_value_changed(value: float) -> void:
		Settings.update_settings(value)


func _on_music_volume_value_changed(value: float) -> void:
		Settings.update_settings(-1.0, value)


func _on_effects_volume_value_changed(value: float) -> void:
		Settings.update_settings(-1.0, -1.0, value)


func _on_sfx_volume_value_changed(value: float) -> void:
		Settings.update_settings(-1.0, -1.0, -1.0, -1.0, value)


func _on_vibration_value_changed(value: float) -> void:
		Settings.update_settings(-1.0, -1.0, -1.0, value)
		Haptics.vibrate(250.0)


func _on_option_button_item_selected(index: int) -> void:
		match index:
				0: TranslationServer.set_locale("en"); print("EN")
				1: TranslationServer.set_locale("ru"); print("RU")


func _on_button_close_pressed() -> void:
		MenuEvents.emit_menu_back_requested()
