class_name Weapon extends Node2D

signal ammo_changed(current: int, max_value: int)

signal reload_started(duration: float)

signal reload_finished()

signal reload_timing_changed()

@export_range(0.0, 10.0, 0.01) var fire_rate := 0.2
@export_range(0, 100, 1) var ammo := 10
@export_range(0.0, 10.0, 0.1) var reload_time := 1.5
@export_range(0, 180, 1) var spread := -2.5
@export var bullets_per_shot_range := Vector2i(1, 1)
@export var bullet_scene: PackedScene
@export_group("Damage")
@export var shoot_sound: AudioStream
@export var reload_sound: AudioStream
@export var scene_path: String
@export_group("Effects")
@export_range(0.05, 1.0, 0.01) var muzzle_flash_time := 0.14
@export_range(1.0, 3.0, 0.05) var muzzle_flash_scale := 1.8
@onready var muzzle := $"Marker2D (Muzzle)"
@onready var _muzzle_flash: Sprite2D = $"Sprite2D (Muzzle Flash)"
@onready var _shoot_timer := Timer.new()
@onready var _reload_timer := Timer.new()

var _current_ammo := ammo
var _can_shoot := true
var _is_reloading := false
var _flash_tween: Tween
var _speed_multiplier := 1.0
var _npc_rate := 1.0

func _ready():
	assert(bullet_scene != null, "Weapon: bullet_scene is not assigned in the editor")
	_shoot_timer.wait_time = fire_rate
	_shoot_timer.one_shot = true
	_shoot_timer.timeout.connect(_on_shoot_cooldown_end)
	add_child(_shoot_timer)
	_reload_timer.wait_time = reload_time
	_reload_timer.one_shot = true
	_reload_timer.timeout.connect(_on_reload_finished)
	add_child(_reload_timer)
	_muzzle_flash.visible = false
	_muzzle_flash.position = muzzle.position

func get_ammo() -> int:
	return _current_ammo

func set_speed_multiplier(multiplier: float) -> void:
	_speed_multiplier = multiplier
	_apply_timing()

func _physics_process(_delta: float) -> void:
	var owner_health := ActorHealth.resolve(get_parent())
	var rate := ActiveSlowTime.actor_rate(owner_health) if owner_health else 1.0
	if rate != _npc_rate:
		_npc_rate = rate
		_apply_timing()
		if _flash_tween and _flash_tween.is_valid():
			_flash_tween.set_speed_scale(rate)

func _apply_timing() -> void:
	_rescale_timer(_shoot_timer, fire_rate / (_speed_multiplier * _npc_rate))
	_rescale_timer(_reload_timer, reload_time / (_speed_multiplier * _npc_rate))
	if _is_reloading:
		reload_timing_changed.emit()

func _rescale_timer(timer: Timer, interval: float) -> void:
	if interval <= 0.0 or is_equal_approx(timer.wait_time, interval):
		return
	if not timer.is_stopped():
		var remaining := timer.time_left / timer.wait_time
		timer.start(interval * remaining)
	timer.wait_time = interval

func get_reload_remaining() -> float:
	return _reload_timer.time_left

func get_reload_duration() -> float:
	return _reload_timer.wait_time

func shoot(source: ActorHealth = null, side := ActorHealth.CombatSide.UNKNOWN) -> int:
	if !_can_shoot || _current_ammo <= 0 || _is_reloading:
		return 0
	var direction = Vector2.RIGHT.rotated(global_rotation)
	_current_ammo -= 1
	ammo_changed.emit(_current_ammo, ammo)
	var bullets_count = randi_range(bullets_per_shot_range.x, bullets_per_shot_range.y)
	for _i in bullets_count:
		var bullet: Bullet = BulletPool.acquire(bullet_scene)
		var bullet_direction = direction.rotated(deg_to_rad(randf_range(-spread, spread)))
		bullet.initialize(bullet_direction, source, side)
		bullet.set_meta(&"pool_key", bullet_scene.resource_path)
		get_tree().current_scene.add_child(bullet)
		bullet.global_position = muzzle.global_position
	if shoot_sound:
		Sfx.play_at(shoot_sound, muzzle.global_position, Vector2(0.92, 1.08))
	_play_muzzle_flash()
	if _current_ammo <= 0:
		reload()
	_can_shoot = false
	_shoot_timer.start()
	return bullets_count

func _play_muzzle_flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_muzzle_flash.visible = true
	_muzzle_flash.position = muzzle.position
	_muzzle_flash.rotation = 0.0
	_muzzle_flash.modulate.a = 1.0
	_muzzle_flash.scale = Vector2.ONE * muzzle_flash_scale
	_flash_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.set_speed_scale(_npc_rate)
	_flash_tween.set_parallel(true)
	_flash_tween.tween_property(_muzzle_flash, "scale", Vector2.ONE, muzzle_flash_time)
	_flash_tween.tween_property(_muzzle_flash, "modulate:a", 0.0, muzzle_flash_time)
	_flash_tween.set_parallel(false)
	_flash_tween.tween_callback(_hide_muzzle_flash)

func _hide_muzzle_flash() -> void:
	_muzzle_flash.visible = false

func reload():
	if _is_reloading || _current_ammo >= ammo:
		return
	_can_shoot = false
	_is_reloading = true
	if reload_sound:
		Sfx.play_at(reload_sound, global_position, Vector2(0.98, 1.02))
	reload_started.emit(_reload_timer.wait_time)
	_reload_timer.start()

func _on_reload_finished():
	_current_ammo = ammo
	_is_reloading = false
	_can_shoot = true
	ammo_changed.emit(_current_ammo, ammo)
	reload_finished.emit()

func _on_shoot_cooldown_end():
	_can_shoot = true
