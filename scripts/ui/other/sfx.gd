extends Node

const DEFAULT_PRESS := preload("res://assets/audio/button_pressed.sfxr")
const DEFAULT_RELEASE := preload("res://assets/audio/button_released.sfxr")

var _player: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamPolyphonic.new()
	_player.bus = &"Master"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	_player.play()

func play_press() -> void:
	_play(DEFAULT_PRESS, Vector2(0.95, 1.05))

func play_release() -> void:
	_play(DEFAULT_RELEASE, Vector2(0.85, 0.95))

func play_stream(stream: AudioStream, pitch_range := Vector2(0.95, 1.05)) -> void:
	_play(stream, pitch_range)

func _play(stream: AudioStream, pitch_range: Vector2) -> void:
	var playback := _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	playback.play_stream(stream, 0.0, 0.0, randf_range(pitch_range.x, pitch_range.y))
