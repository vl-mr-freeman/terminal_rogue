class_name Weapon extends Node2D

## Факты оружия для подписчиков (релей игрока → PlayerEvents).
signal ammo_changed(current: int, max: int)
signal reload_started(duration: float)
signal reload_finished()

@export_range(0.0, 10.0, 0.01) var fire_rate := 0.2
@export_range(0, 100, 1) var ammo := 10
@export_range(0.0, 10.0, 0.1) var reload_time := 1.5
@export_range(0, 180, 1) var spread := -2.5
@export var bullets_per_shot_range := Vector2i(1, 1)
@export var bullet_scene: PackedScene

@export var scene_path: String

@onready var muzzle := $"Marker2D (Muzzle)"
@onready var pickup_area := $"Area2D (Pickup)"
@onready var audio_stream := $"AudioStreamPlayer2D"
@onready var animation := $"AnimationPlayer"
@onready var shadow := $"Shadow"

@onready var _shoot_timer := Timer.new()
@onready var _reload_timer := Timer.new()

var _current_ammo := ammo
var _can_shoot := true
var _is_reloading := false

func _ready():
		_shoot_timer.wait_time = fire_rate
		_shoot_timer.one_shot = true
		_shoot_timer.timeout.connect(_on_shoot_cooldown_end)
		add_child(_shoot_timer)

		_reload_timer.wait_time = reload_time
		_reload_timer.one_shot = true
		_reload_timer.timeout.connect(_on_reload_finished)
		add_child(_reload_timer)

func set_pickable(enabled: bool):
		pickup_area.monitorable = enabled
		animation.active = enabled
		shadow.visible = enabled

func is_pickable() -> bool:
		return pickup_area.monitorable

func get_ammo() -> int:
		return _current_ammo

func shoot() -> int:
		if !_can_shoot || _current_ammo <= 0 || _is_reloading:
				return 0

		var direction = Vector2.RIGHT.rotated(global_rotation)
		_current_ammo -= 1
		ammo_changed.emit(_current_ammo, ammo)

		var bullets_count = randi_range(bullets_per_shot_range.x, bullets_per_shot_range.y)
		for _i in bullets_count:
				var bullet: Bullet = bullet_scene.instantiate() 
				var bullet_direction = direction.rotated(deg_to_rad(randf_range(-spread, spread)))
				bullet.initialize(bullet_direction)
				get_tree().current_scene.add_child(bullet)
				bullet.global_position = muzzle.global_position
		
		audio_stream.pitch_scale = randf_range(0.75, 1.25)
		audio_stream.play()
		
		if _current_ammo <= 0:
				reload()
		
		_can_shoot = false
		_shoot_timer.start()
		
		return bullets_count

func reload():
		if _is_reloading || _current_ammo >= ammo:
				return
		
		_can_shoot = false
		_is_reloading = true
		
		reload_started.emit(reload_time)
		_reload_timer.start()
		
func _on_reload_finished():
		_current_ammo = ammo
		_is_reloading = false
		_can_shoot = true
		ammo_changed.emit(_current_ammo, ammo)
		reload_finished.emit()

func _on_shoot_cooldown_end():
		_can_shoot = true
