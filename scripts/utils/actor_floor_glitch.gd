class_name ActorFloorGlitch
extends Node
## Глитч пола под актёром вместо спрайта-тени.
##
## Каждый кадр сообщает TileMapGenerator клетку под актёром, и тайлсет-шейдер
## глитчит пол под ним и вокруг (тот же эффект, что на границах комнаты).
## Пока актёр жив — пятно держится и за движущимся актёром тянется хвост:
## клетки, которые перестали обновляться, шейдер гасит за actor_trail_time
## секунд (uniform в rain_glitch.gdshader), так что после смерти/подбора
## след плавно исчезает сам.

@export var strength := 1.0
@export var offset := Vector2.ZERO

var _generator: TileMapGenerator
var _health: ActorHealth


func _ready() -> void:
	_resolve_generator()
	_health = get_parent().get_node_or_null("ActorHealth") as ActorHealth


func _process(_delta: float) -> void:
	if _generator == null:
		_resolve_generator()
		if _generator == null:
			return
	if _health != null and _health.is_dead():
		return  # умер: перестаём освежать пятно — след затухает вместе с телом
	var parent := get_parent()
	if parent is Node2D:
		_generator.paint_actor_glitch((parent as Node2D).global_position + offset, strength)


func _resolve_generator() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		_generator = scene.get_node_or_null("TilemapGenerator") as TileMapGenerator
