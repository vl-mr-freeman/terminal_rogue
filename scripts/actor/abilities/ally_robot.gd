class_name AllyRobot extends CharacterBody2D

@export var spawn_offset := Vector2(32, -12)
@export_range(1.0, 1000.0, 1.0) var chase_speed := 260.0
@export_range(1.0, 300.0, 1.0) var attack_distance := 120.0
@export_range(0.1, 12.0, 0.1) var burst_duration := 4.0
@export_range(0.1, 5.0, 0.1) var burst_pause := 1.2
@export_range(10.0, 200.0, 1.0) var patrol_radius := 64.0
@export_range(10.0, 200.0, 1.0) var patrol_speed := 65.0
@onready var _mount: Node2D = $WeaponMount
@onready var _detector: ActorDetector = $"Aim Detector"
@onready var _navigation: NavigationAgent2D = $NavigationAgent2D
var _player: ActorMovement
var _weapon: Weapon
var _origin: Vector2
var _waypoint: Vector2
var _patrol_rng := RandomNumberGenerator.new()
var _patrol_time := 0.0
var _cycle_left := 0.0


func setup(player: ActorMovement, weapon: Weapon) -> void:
	_player = player
	global_position = player.global_position
	move_and_collide(spawn_offset)
	_origin = global_position
	_weapon = weapon
	_mount.add_child(weapon)
	weapon.transform = Transform2D.IDENTITY
	weapon.muzzle.position = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		queue_free()
		return
	_cycle_left = maxf(0.0, _cycle_left - delta)
	var target := _detector.nearest_target
	var can_fire := target != null
	if not target:
		target = _nearest_enemy()
	if not target:
		_patrol(delta)
		return
	_patrol_time = 0.0
	var distance := global_position.distance_to(target.global_position)
	var stop_distance := attack_distance if can_fire else 0.0
	if distance > stop_distance:
		_walk_to(target.global_position, minf(chase_speed, (distance - stop_distance) / delta))
	if can_fire and not global_position.is_equal_approx(target.global_position):
		_fire_at(target.global_position)


func _fire_at(point: Vector2) -> void:
	# Цикл начинается с первого выстрела, последние burst_pause секунд отводятся на паузу.
	var ready := is_zero_approx(_cycle_left)
	if not ready and (_cycle_left < burst_pause or is_equal_approx(_cycle_left, burst_pause)):
		return
	_mount.look_at(point)
	if _weapon.shoot(null, ActorHealth.CombatSide.ALLY) > 0 and ready:
		_cycle_left = burst_duration + burst_pause


func _patrol(delta: float) -> void:
	_patrol_time -= delta
	if _patrol_time <= 0.0:
		_waypoint = _origin + Vector2.RIGHT.rotated(_patrol_rng.randf() * TAU) * patrol_radius
		_patrol_time = 2.5
	var before := global_position
	_walk_to(_waypoint, patrol_speed)
	if global_position.is_equal_approx(before) and global_position.distance_to(_waypoint) > 8.0:
		_patrol_time = minf(_patrol_time, 0.3)


func _walk_to(destination: Vector2, speed: float) -> void:
	var next := destination
	var map := _navigation.get_navigation_map()
	if map.is_valid() and NavigationServer2D.map_get_iteration_id(map) > 0:
		if _navigation.target_position.distance_squared_to(destination) > 16.0 or not _navigation.is_target_reachable():
			_navigation.target_position = destination
		var point := _navigation.get_next_path_position()
		if not _navigation.get_current_navigation_path().is_empty():
			next = point
	if global_position.distance_to(next) <= 2.0:
		return
	velocity = global_position.direction_to(next) * speed
	move_and_slide()


func _nearest_enemy() -> ActorHealth:
	var nearest: ActorHealth
	var best_distance := INF
	for enemy in ActorHealth.opponents_of_player(self):
		var distance := global_position.distance_squared_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = enemy
	return nearest
