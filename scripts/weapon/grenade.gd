class_name Grenade extends Bullet
## Граната: при любом касании взрывается. Урон — по площади через
## DamageSource «Area2D (Explosion)»: у него auto_apply = false, потому что
## зона взрыва живёт вместе с летящей гранатой (иначе она жгла всё вокруг
## по пути), урон наносится разово методом burst() в момент взрыва.
##
## Звук взрыва задаётся в сцене (экспорт-свойство, без preload в коде) и
## играется позиционно через autoload Sfx.play_at: плеер живёт в текущей
## сцене, поэтому граната может освободиться сразу после запуска.

## Звук взрыва (меняется в сцене, не в коде).
@export var explosion_sound: AudioStream

@onready var _explosion: DamageSource = $"Area2D (Explosion)"


func _on_damage(_damaged: Node2D) -> void:
        if is_queued_for_deletion():
                return
        if explosion_sound:
                Sfx.play_at(explosion_sound, global_position, Vector2(0.95, 1.05))
        queue_free()
        _explosion.burst()
