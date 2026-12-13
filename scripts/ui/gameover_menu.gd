class_name GameoverMenu extends Control

@onready var _ads_progress_bar: TextureProgressBar = $"CanvasLayer/HBoxContainer/TextureProgressBar (Ads)"
@onready var _audio_stream: AudioStreamPlayer2D = $AudioStreamPlayer2D
@onready var _timer: Timer = $"Timer"

@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

func _ready() -> void:
	if _canvas_layer.visible:
		_timer.start()
		
		_ads_progress_bar.max_value = _timer.wait_time
		_ads_progress_bar.value = _timer.wait_time

func set_visibility(visible: bool) -> void:
	_canvas_layer.visible = visible
	
	if visible: _timer.start()
	else: _timer.stop()

func _process(_delta: float) -> void:
	if not _timer.is_stopped():
		_ads_progress_bar.value = _timer.time_left
		
func _on_touch_screen_button_resume_pressed() -> void:
	_audio_stream.stream = AudioSources.BUTTON_PRESSED
	_audio_stream.play()
	
	_timer.stop()

	_ads_progress_bar.value = _timer.wait_time

func _on_touch_screen_button_resume_released() -> void:
	_restart_game()

func _on_touch_screen_button_ads_pressed() -> void:
	_audio_stream.stream = AudioSources.BUTTON_PRESSED
	_audio_stream.play()
	
	_timer.stop()
	
	_ads_progress_bar.value = _timer.wait_time

func _on_touch_screen_button_ads_released() -> void:
	# TODO: Play ad and restore game
	pass

func _on_timer_timeout() -> void:
	_restart_game()

func _restart_game() -> void:
	_timer.stop()
	get_tree().reload_current_scene()
