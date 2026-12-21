extends Node

@export var press_sound: AudioStream
@export var release_sound: AudioStream

var _player: AudioStreamPlayer
var _music: AudioStreamPlayer


func _ready() -> void:
	assert(press_sound != null, "Sfx: press_sound is not assigned in the editor")
	assert(release_sound != null, "Sfx: release_sound is not assigned in the editor")
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamPolyphonic.new()
	_player.bus = _resolve_bus(&"SFX")
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	_player.play()


func play_press() -> void:
	_play(press_sound, Vector2(0.95, 1.05))


func play_release() -> void:
	_play(release_sound, Vector2(0.85, 0.95))


func play_stream(stream: AudioStream, pitch_range := Vector2(0.95, 1.05)) -> void:
	_play(stream, pitch_range)


func _play(stream: AudioStream, pitch_range: Vector2) -> void:
	var playback := _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	playback.play_stream(stream, 0.0, 0.0, randf_range(pitch_range.x, pitch_range.y))


func play_at(
	stream: AudioStream, at_global_position: Vector2, pitch_range := Vector2(0.95, 1.05), volume_db := 0.0
) -> void:
	if stream == null:
		return
	var world := get_tree().current_scene
	if world == null:
		return
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = _resolve_bus(&"VFX")
	player.volume_db = volume_db
	player.pitch_scale = randf_range(pitch_range.x, pitch_range.y)
	world.add_child(player)
	player.global_position = at_global_position
	player.finished.connect(player.queue_free)
	player.play()


func play_music(stream: AudioStream, volume_db := 0.0) -> void:
	if stream == null:
		return
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.bus = _resolve_bus(&"Music")
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_music)
	if _music.stream == stream and _music.playing:
		return
	_music.stream = stream
	_music.volume_db = volume_db
	_music.play()


func stop_music() -> void:
	if _music:
		_music.stop()


var music_pitch: float:
	get:
		return _music.pitch_scale if _music else 1.0
	set(value):
		if _music:
			_music.pitch_scale = value


func _resolve_bus(bus: StringName) -> StringName:
	return bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
