class_name Grenade extends Bullet

@export var explosion_sound: AudioStream
@onready var _explosion: DamageSource = $"Area2D (Explosion)"

func _on_damage(_damaged: Node2D) -> void:
        if _released:
                return
        _released = true
        _explosion.burst()
        _spawn_effect()
        if explosion_sound:
                Sfx.play_at(explosion_sound, global_position, Vector2(0.95, 1.05))
        despawn()
