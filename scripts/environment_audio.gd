class_name EnvironmentAudio extends AudioStreamPlayer2D

@export var health: ActorHealth
@export var interpolation_speed: float = 0.35

@onready var _target_pitch := 1.25

func _physics_process(delta: float) -> void:
	var target_pitch = lerp(1.75, 1.25, health._health_current / health._health_max)
	pitch_scale = lerp(pitch_scale, target_pitch, interpolation_speed * delta)
	print(health._health_current)
