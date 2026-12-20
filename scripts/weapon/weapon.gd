class_name Weapon extends Node2D

signal ammo_changed(current: int, max_value: int)

signal reload_started(duration: float)

signal reload_finished

signal reload_timing_changed(duration: float, remaining: float)

@export_range(0.0, 10.0, 0.01) var fire_rate := 0.2
@export_range(0, 100, 1) var magazine_size := 10
@export_range(0.0, 10.0, 0.1) var reload_time := 1.5
@export_range(0, 180, 1) var spread := -2.5
@export var bullets_per_shot_range := Vector2i(1, 1)
@export var bullet_scene: PackedScene
@export_group("Damage")
@export var shoot_sound: AudioStream
@export var reload_sound: AudioStream
@export var scene_path: String
@onready var muzzle := $"Marker2D (Muzzle)"
@onready var _shoot_timer := Timer.new()
@onready var _reload_timer := Timer.new()

var ammo := 0

var speed_multiplier: float:
	get:
		return _speed_multiplier
	set(value):
		var next := maxf(value, 0.001)
		if _shoot_timer != null and not is_equal_approx(_speed_multiplier, next):
			_rescale_timer(_shoot_timer, fire_rate / next)
			_rescale_timer(_reload_timer, reload_time / next)
			if _is_reloading:
				reload_timing_changed.emit(_reload_timer.wait_time, _reload_timer.time_left)
		_speed_multiplier = next

var reloading: bool:
	get:
		return _is_reloading

var reload_duration: float:
	get:
		return _reload_timer.wait_time

var reload_remaining: float:
	get:
		return _reload_timer.time_left

var _speed_multiplier := 1.0
var _can_shoot := true
var _is_reloading := false


func _ready():
	assert(bullet_scene != null, "Weapon: bullet_scene is not assigned in the editor")
	ammo = magazine_size
	_shoot_timer.wait_time = fire_rate / _speed_multiplier
	_shoot_timer.one_shot = true
	_shoot_timer.timeout.connect(_on_shoot_cooldown_end)
	add_child(_shoot_timer)
	_reload_timer.wait_time = reload_time / _speed_multiplier
	_reload_timer.one_shot = true
	_reload_timer.timeout.connect(_on_reload_finished)
	add_child(_reload_timer)


func _rescale_timer(timer: Timer, interval: float) -> void:
	if interval <= 0.0 or is_equal_approx(timer.wait_time, interval):
		return
	if not timer.is_stopped():
		var remaining := timer.time_left / timer.wait_time
		timer.start(interval * remaining)
	timer.wait_time = interval


func shoot(source: ActorHealth = null) -> int:
	if !_can_shoot || ammo <= 0 || _is_reloading:
		return 0
	var direction := Vector2.RIGHT.rotated(global_rotation)
	ammo -= 1
	ammo_changed.emit(ammo, magazine_size)
	var bullets_count := randi_range(bullets_per_shot_range.x, bullets_per_shot_range.y)
	for _i in bullets_count:
		var bullet: Bullet = bullet_scene.instantiate()
		var bullet_direction := direction.rotated(deg_to_rad(randf_range(-spread, spread)))
		bullet.initialize(bullet_direction, source)
		get_tree().current_scene.add_child(bullet)
		bullet.global_position = muzzle.global_position
	if shoot_sound:
		Sfx.play_at(shoot_sound, muzzle.global_position, Vector2(0.92, 1.08))
	if ammo <= 0:
		reload()
	_can_shoot = false
	_shoot_timer.start()
	return bullets_count


func reload() -> void:
	if _is_reloading || ammo >= magazine_size:
		return
	_can_shoot = false
	_is_reloading = true
	if reload_sound:
		Sfx.play_at(reload_sound, global_position, Vector2(0.98, 1.02))
	reload_started.emit(_reload_timer.wait_time)
	_reload_timer.start()


func _on_reload_finished():
	ammo = magazine_size
	_is_reloading = false
	_can_shoot = true
	ammo_changed.emit(ammo, magazine_size)
	reload_finished.emit()
	reload_timing_changed.emit(0.0, 0.0)


func _on_shoot_cooldown_end():
	_can_shoot = true
