class_name ActorAimer
extends Node2D

@export_range(0.0, 100.0, 0.5) var rotation_speed := 7.5
var _target_position := Vector2.ZERO


func _ready() -> void:
	var weapon_control := get_node_or_null("../WeaponControl") as WeaponControl
	if weapon_control:
		weapon_control.aim_target_changed.connect(_on_aim_target_changed)


func _on_aim_target_changed(target: Vector2) -> void:
	_target_position = target


func _physics_process(delta: float) -> void:
	if _target_position.length() <= 0.1:
		return
	if _target_position.x < 0:
		scale.y = -1.0
	elif _target_position.x > 0:
		scale.y = 1.0
	global_rotation = lerp_angle(global_rotation, _target_position.angle(), rotation_speed * delta * ActiveSlowTime.actor_rate(get_parent()))
