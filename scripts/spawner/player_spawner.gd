class_name PlayerSpawner extends Node2D

@export var player_scene: PackedScene
@export var default_weapon_scene: PackedScene
@export var tilemap_generator_path: NodePath = ^"../TilemapGenerator"
@export var spawn_reveal_time := 0.9

var _player: Node2D


func _ready() -> void:
	assert(player_scene != null, "PlayerSpawner: player_scene is not assigned in the editor")
	assert(default_weapon_scene != null, "PlayerSpawner: default_weapon_scene is not assigned in the editor")
	_spawn.call_deferred()


func _spawn() -> void:
	if _player != null or player_scene == null:
		return
	var generator := get_node(tilemap_generator_path) as TileMapGenerator
	var pos := generator.spawn_world_pos if generator else Vector2.ZERO
	_player = player_scene.instantiate()
	get_tree().current_scene.add_child(_player)
	_player.global_position = pos
	if _player_equipment().current_weapons.is_empty():
		_give_weapon()
		_give_weapon()
	_reveal_player()


func _reveal_player() -> void:
	if _player == null or not _player.is_inside_tree():
		return
	var roots: Array = [_player]
	for weapon in _player_equipment().current_weapons:
		roots.append(weapon)
	GlitchFx.materialize(self, roots, spawn_reveal_time)


func _give_weapon() -> void:
	if default_weapon_scene == null:
		return
	var weapon: Weapon = default_weapon_scene.instantiate()
	get_tree().current_scene.add_child(weapon)
	_player_equipment().pickup_weapon(weapon)


func _player_equipment() -> ActorEquipment:
	assert(_player.has_node("ActorEquipment"), "Player scene requires an ActorEquipment node")
	return _player.get_node("ActorEquipment") as ActorEquipment
