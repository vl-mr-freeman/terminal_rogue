class_name EnvironmentMusic extends Node

@export var music_stream: AudioStream
@export var interpolation_speed: float = 0.35
## Pitch при полном здоровье и при нуле.
@export var pitch_healthy := 1.25
@export var pitch_dying := 1.75

var _health_ratio := 1.0


func _ready() -> void:
		if music_stream is AudioStreamMP3:
				(music_stream as AudioStreamMP3).loop = true
		PlayerEvents.health_changed.connect(_on_health_changed)
		
		var target_pitch := lerpf(pitch_dying, pitch_healthy, _health_ratio)
		Sfx.set_music_pitch(target_pitch)
		
		Sfx.play_music(music_stream)

func _exit_tree() -> void:
		PlayerEvents.health_changed.disconnect(_on_health_changed)
		Sfx.stop_music()


func _on_health_changed(current: float, max: float) -> void:
		_health_ratio = clampf(current / maxf(max, 0.001), 0.0, 1.0)


func _physics_process(delta: float) -> void:
		var target_pitch := lerpf(pitch_dying, pitch_healthy, _health_ratio)
		var pitch := Sfx.get_music_pitch()
		Sfx.set_music_pitch(lerpf(pitch, target_pitch, interpolation_speed * delta))
