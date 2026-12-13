class_name MainMenu extends Control

@onready var game_menu: InGameMenu =  $"../InGameMenu"
@onready var settings_menu: SettingsMenu =  $"../SettingsMenu"
@onready var statistics_menu: StatisticsMenu = $"../StatisticsMenu"
@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

@onready var audio_stream: AudioStreamPlayer2D = $AudioStreamPlayer2D

func set_visibility(visible: bool) -> void:
	_canvas_layer.visible = visible

func _on_touch_screen_button_play_released() -> void:
	get_tree().paused = false
	game_menu.set_visibility(true)
	settings_menu.set_visibility(false)
	statistics_menu.set_visibility(false)
	set_visibility(false)

func _on_touch_screen_button_settings_released() -> void:
	settings_menu.switch_visibility()
	statistics_menu.set_visibility(false)

func _on_touch_screen_button_quit_released() -> void:
	get_tree().quit()

func _on_touch_screen_button_play_pressed() -> void:
	audio_stream.stream = AudioSources.BUTTON_PRESSED
	audio_stream.play()

func _on_touch_screen_button_settings_pressed() -> void:
	audio_stream.stream = AudioSources.BUTTON_PRESSED
	audio_stream.play()

func _on_touch_screen_button_quit_pressed() -> void:
	audio_stream.stream = AudioSources.ERROR
	audio_stream.play()


func _on_touch_screen_button_statistics_released() -> void:
	statistics_menu.switch_visibility()
	settings_menu.set_visibility(false)

func _on_touch_screen_button_statistics_pressed() -> void:
	audio_stream.stream = AudioSources.BUTTON_PRESSED
	audio_stream.play()
