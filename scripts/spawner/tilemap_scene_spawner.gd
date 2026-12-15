class_name TilemapSceneSpawner extends Node2D

@export var is_active: bool = true

func get_random_spawn_position() -> Vector2:
	var map_rid = get_world_2d().navigation_map
	return NavigationServer2D.map_get_random_point(map_rid, 1, false)

func spawn_at_random_position(scene: PackedScene) -> Node2D:
	if not is_active or not scene:
		return null
	var instance = scene.instantiate()
	get_tree().current_scene.add_child(instance)
	instance.global_position = get_random_spawn_position()
	return instance
