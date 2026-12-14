class_name Director extends Node2D

@onready var _tilemap_generator: TileMapGenerator = $"Tilemap Generator"
@onready var _tilemap_spawner: TilemapSpawner = $"Tilemap Spawner"

@onready var _player_scene: PackedScene = preload("res://scenes/actor/player/player.tscn")

var _room_count := 0

var _player_controller: PlayerController

var _after_next_room_timer := Timer.new()
var _wave_delay_timer := Timer.new()
var _enemy_spawn_timer := Timer.new()

var _can_spawn := true
var _is_wave_active := false

var _spawned_count_range := Vector2i(6, 9)
var _spawned_count_in_wave_range := Vector2i(1, 3)
var _spawned_count := 0
var _wave_count_range := Vector2i(1, 3)
var _wave_count := 0
var _current_wave := -1
var _enemies_to_spawn_in_current_wave := 0

func _ready() -> void:
	var load_data := SaveLoad.load_data()
	
	_player_controller = _player_scene.instantiate()
	get_tree().current_scene.add_child(_player_controller)
	
	if load_data:
		_room_count = load_data._room_count
		_player_controller.health._health_current = load_data._player_health
		for weapon_scene_path in load_data._weapons_scene_paths:
			var weapon_scene: Weapon = load(weapon_scene_path).instantiate()
			get_tree().current_scene.add_child(weapon_scene)
			_player_controller.equipment.pickup_weapon(weapon_scene)

	if !load_data or load_data._weapons_scene_paths.is_empty():
		var weapon_scene: Weapon = preload("res://scenes/weapon/pioner.tscn").instantiate()
		get_tree().current_scene.add_child(weapon_scene)
		_player_controller.equipment.pickup_weapon(weapon_scene)
	
	get_tree().paused = true
		
	# Настройка таймеров
	_after_next_room_timer.wait_time = 1.0
	_after_next_room_timer.one_shot = true
	_after_next_room_timer.timeout.connect(_after_next_room)
	add_child(_after_next_room_timer)
	
	_wave_delay_timer.wait_time = 1.0
	_wave_delay_timer.one_shot = true
	_wave_delay_timer.timeout.connect(_start_next_wave)
	add_child(_wave_delay_timer)
	
	_enemy_spawn_timer.one_shot = true
	_enemy_spawn_timer.timeout.connect(_spawn_enemy_in_wave)
	add_child(_enemy_spawn_timer)
	
	# Инициализация игры
	get_tree().paused = true

	# Создаем первую комнату и начинаем волны
	var first_room = _tilemap_generator.generate_next_room()
	_start_wave_spawning()

func _start_wave_spawning() -> void:
	_can_spawn = true
	_is_wave_active = true
	_spawned_count = randi_range(_spawned_count_range.x, _spawned_count_range.y)
	_wave_count = randi_range(_wave_count_range.x, _wave_count_range.y)
	_current_wave = 0
	_start_next_wave()

func _start_next_wave() -> void:
	if _current_wave < _wave_count:
		_current_wave += 1
		_enemies_to_spawn_in_current_wave = randi_range(_spawned_count_in_wave_range.x, _spawned_count_in_wave_range.y)
		_enemy_spawn_timer.start(0.5)
	else:
		# Все волны завершены
		_is_wave_active = false

func _spawn_enemy_in_wave() -> void:
	if _enemies_to_spawn_in_current_wave > 0 and _spawned_count > 0:
		_tilemap_spawner.spawn(1)
		_enemies_to_spawn_in_current_wave -= 1
		_spawned_count -= 1
		
		if _enemies_to_spawn_in_current_wave > 0 and _spawned_count > 0:
			_enemy_spawn_timer.start(randf_range(0.3, 0.8))
		else:
			_wave_delay_timer.start(randf_range(1.0, 2.0))

func _after_next_room() -> void:
	_tilemap_generator.destroy_previous_room()
	
	_room_count += 1
	
	var save_data := SaveData.new()
	save_data._room_count = _room_count
	save_data._player_health = _player_controller.health._health_current
	for weapon in _player_controller.equipment._weapons:
		save_data._weapons_scene_paths.append(weapon.scene_path)
	SaveLoad.save(save_data)
	
	_start_wave_spawning()
