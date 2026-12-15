class_name PlayerSpawner extends Node2D
## Спавнит игрока в центре первой комнаты, восстанавливая состояние из сейва:
## здоровье (current и max), защиту и оружие. Без сейва выдаёт пионер.
##
## Подписки — в _enter_tree: фаза входа в дерево завершается раньше
## любого _ready, поэтому события от TilemapGenerator и SaveFlow
## не будут пропущены независимо от порядка узлов в сцене.

const PLAYER_SCENE := preload("res://scenes/actor/player/player.tscn")
const DEFAULT_WEAPON_SCENE := preload("res://scenes/weapon/pioner.tscn")

var _save_data: SaveData
var _room_center := Vector2.ZERO
var _has_room := false
var _spawned := false

func _enter_tree() -> void:
	GameEvents.room_generated.connect(_on_room_generated)
	SaveEvents.loaded.connect(_on_loaded)

func _exit_tree() -> void:
	GameEvents.room_generated.disconnect(_on_room_generated)
	SaveEvents.loaded.disconnect(_on_loaded)

func _on_loaded(save_data: SaveData) -> void:
	_save_data = save_data
	_try_spawn.call_deferred()

func _on_room_generated(room_index: int, center_world: Vector2, _spawn_points: Array[Vector2]) -> void:
	if room_index == 0:
		_room_center = center_world
		_has_room = true
		_try_spawn.call_deferred()

func _try_spawn() -> void:
	if _spawned or not _has_room:
		return
	_spawned = true

	var player: PlayerController = PLAYER_SCENE.instantiate()
	get_tree().current_scene.add_child(player)
	player.global_position = _room_center

	if _save_data:
		player.health.set_health(_save_data._player_health, _save_data._player_health_max)
		player.health.set_protection(_save_data._player_protection, _save_data._player_protection_max)

		for weapon_scene_path in _save_data._weapons_scene_paths:
			var weapon_scene: Weapon = load(weapon_scene_path).instantiate()
			get_tree().current_scene.add_child(weapon_scene)
			player.equipment.pickup_weapon(weapon_scene)

	if player.equipment.get_current_weapons().is_empty():
		var weapon_scene: Weapon = DEFAULT_WEAPON_SCENE.instantiate()
		get_tree().current_scene.add_child(weapon_scene)
		player.equipment.pickup_weapon(weapon_scene)
