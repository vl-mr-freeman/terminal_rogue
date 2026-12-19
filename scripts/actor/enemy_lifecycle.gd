class_name EnemyLifecycle
extends Node2D
## Жизненный цикл врага: проявление при спавне и испарение при смерти.
## Пока враг «проявляется», он выключен (движение и огонь стоят) — соседи
## включают себя по сигналам materialized/vanishing, соединённым в сцене.
##
## Соединяется сценой ([connection]):
##   ActorHealth.died          → on_died
##   materialized              → "." enable            (ActorMovement)
##   materialized              → WeaponControl.enable_fire
##   vanishing                 → "." disable
##   vanishing                 → WeaponControl.disable_fire
##
## Дроп хила настраивается в сцене (heal_scene + heal_drop_chance).

## Враг проявился и включился (движение/огонь соседей можно включать).
signal materialized()
## Враг умирает: соседям пора выключиться, тело начинает испаряться.
signal vanishing()

@export_group("Death")
## Сцена хила, изредка выпадающая из врага. Пусто — не выпадает.
@export var heal_scene: PackedScene
@export_range(0.0, 1.0, 0.01) var heal_drop_chance := 0.1

var _dying := false

@onready var _sprite: GlitchEffector = get_parent().get_node_or_null("AnimatedSprite2D") as GlitchEffector


func _ready() -> void:
        # Проявление при спавне: враг стоит выключенным, пока эффект не доиграл.
        var tween: Tween = _sprite.appear() if _sprite else null
        if tween:
                await tween.finished
        materialized.emit()


func on_died(_source: ActorHealth, _allow_chain: bool) -> void:
        if _dying:
                return
        _dying = true

        # Факт «враг уничтожен» — для глобального счёта очков.
        GameEvents.enemy_killed.emit()
        # Сначала выключаем соседей (движение, огонь), потом испаряем тело.
        vanishing.emit()

        if heal_scene and randf() < heal_drop_chance:
                var heal := heal_scene.instantiate()
                get_tree().current_scene.add_child.call_deferred(heal)
                heal.global_position = get_parent().global_position

        var tween: Tween = _sprite.disappear() if _sprite else null
        if tween:
                await tween.finished
        get_parent().queue_free()
