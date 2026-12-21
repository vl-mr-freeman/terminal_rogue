class_name TilemapSceneSpawner extends Node2D

@export var is_active: bool = true

var random_spawn_position: Vector2:
	get:
		var map_rid := get_world_2d().navigation_map
		return NavigationServer2D.map_get_random_point(map_rid, 1, false)


func spawn_at_random_position(scene: PackedScene) -> Node2D:
	if not is_active or not scene:
		return null
	var instance := scene.instantiate() as Node2D
	if instance == null:
		return null
	get_tree().current_scene.add_child(instance)
	instance.global_position = random_spawn_position
	return instance
