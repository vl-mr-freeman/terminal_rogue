class_name Grenade extends Bullet

@export var explosion_sound: AudioStream

@onready var _explosion: DamageSource = $"Area2D (Explosion)"

func _on_damage(_damaged: Node2D) -> void:
	if is_queued_for_deletion():
			return

	Sfx.play_at(explosion_sound, global_position, Vector2(0.95, 1.05))

	queue_free()
	_explosion.burst()
