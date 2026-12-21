class_name EnemyLifecycle
extends Node

signal materialized

signal vanishing

@export_group("Death")
@export var heal_scene: PackedScene
@export_range(0.0, 1.0, 0.01) var heal_drop_chance := 0.1
var _dying := false
@onready var _sprite: GlitchEffector = $"../AnimatedSprite2D"


func _ready() -> void:
	assert(_sprite != null, "EnemyLifecycle requires a GlitchEffector sibling node")
	var tween: Tween = _sprite.appear()
	if tween:
		await tween.finished
	materialized.emit()


func on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	if _dying:
		return
	_dying = true
	var health := get_node("../ActorHealth") as ActorHealth
	GameEvents.emit_enemy_killed(health.killed_by_ally)
	vanishing.emit()
	if heal_scene and randf() < heal_drop_chance:
		var heal := heal_scene.instantiate()
		get_tree().current_scene.add_child.call_deferred(heal)
		heal.global_position = get_parent().global_position
	var tween: Tween = _sprite.disappear()
	if tween:
		await tween.finished
	get_parent().queue_free()
