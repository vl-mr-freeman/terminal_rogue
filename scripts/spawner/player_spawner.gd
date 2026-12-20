class_name PlayerSpawner extends Node2D
## Спавнит игрока сразу при старте сцены — на клетке триггера, ещё ДО
## генерации комнаты (комната проявится, когда игрок выстоит на триггере).
## Восстанавливает состояние из сейва: здоровье (current и max), защиту
## и оружие. Без сейва выдаёт пионер.
##
## Корень сцены игрока — CharacterBody2D с ActorMovement (группа Player);
## компоненты спавнер находит по именам узлов — контроллеров в сцене нет.

const PLAYER_SCENE := preload("res://scenes/actor/player/player.tscn")
const DEFAULT_WEAPON_SCENE := preload("res://scenes/weapon/pioner.tscn")

## Генератор знает мировую позицию клетки спавна (spawn_cell → мир).
@export var tilemap_generator_path: NodePath = ^"../TilemapGenerator"

## Время проявления игрока и его оружия из глитчей при старте сцены
## (в реальных секундах — анимация работает и при паузе menu_main).
@export var spawn_reveal_time := 0.9

var _save_data: SaveData
var _player: Node2D

func _enter_tree() -> void:
	SaveEvents.loaded.connect(_on_loaded)

func _exit_tree() -> void:
	SaveEvents.loaded.disconnect(_on_loaded)

func _ready() -> void:
	_spawn.call_deferred()

func _on_loaded(save_data: SaveData) -> void:
	_save_data = save_data
	if _player != null:
		_apply_save()

func _spawn() -> void:
	if _player != null:
		return
	var pos := Vector2.ZERO
	var gen := get_node_or_null(tilemap_generator_path)
	if gen != null and gen.has_method("get_spawn_world_pos"):
		pos = gen.get_spawn_world_pos()

	_player = PLAYER_SCENE.instantiate()
	get_tree().current_scene.add_child(_player)
	_player.global_position = pos
	_apply_save()
	_reveal_player()

## Игрок и его оружие проявляются из глитчей при старте сцены (и после
## любой перезагрузки). Реальное время: в этот момент открыто menu_main
## и Engine.time_scale = 0 — обычный Tween здесь замер бы навсегда.
func _reveal_player() -> void:
	if _player == null or not _player.is_inside_tree():
		return
	var roots: Array = [_player]
	for weapon in _player_equipment().get_current_weapons():
		roots.append(weapon)
	GlitchFx.materialize(self, roots, spawn_reveal_time)

func _apply_save() -> void:
	if _player == null:
		return
	if _save_data:
		var health := _player_health()
		# Запись в свойства — легальный способ задать и current, и max.
		health.health_max = _save_data._player_health_max
		health.health = _save_data._player_health
		health.protection_max = _save_data._player_protection_max
		health.protection = _save_data._player_protection

		for weapon_scene_path in _save_data._weapons_scene_paths:
			var weapon_scene: Weapon = load(weapon_scene_path).instantiate()
			get_tree().current_scene.add_child(weapon_scene)
			_player_equipment().pickup_weapon(weapon_scene)

	if _player_equipment().get_current_weapons().is_empty():
		var weapon_scene: Weapon = DEFAULT_WEAPON_SCENE.instantiate()
		get_tree().current_scene.add_child(weapon_scene)
		_player_equipment().pickup_weapon(weapon_scene)

		var weapon_scene2: Weapon = DEFAULT_WEAPON_SCENE.instantiate()
		get_tree().current_scene.add_child(weapon_scene2)
		_player_equipment().pickup_weapon(weapon_scene2)
		
		var passive : PassiveAbility = _player.get_node_or_null("PassiveAbility")
		passive.apply_passive("01")


## Компоненты сцены игрока (состав сцены знает только спавнер игрока).
func _player_health() -> ActorHealth:
	return _player.get_node("ActorHealth") as ActorHealth

func _player_equipment() -> ActorEquipment:
	return _player.get_node("ActorEquipment") as ActorEquipment
