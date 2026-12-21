class_name WeaponControl
extends Node

signal aim_target_changed(target_position: Vector2)

@export_group("Fire policy")
@export var require_aim_target := false
@export var fire_enabled := true
@export var haptic_feedback := false

@onready var _actor: Node2D = get_parent() as Node2D
@onready var _health_source: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"

var _weapons: Array[Weapon] = []
var _aim_target: Node2D
var _fallback_direction := Vector2.ZERO
var stunned := false
var _firing := false


func _ready() -> void:
	assert(_actor != null, "WeaponControl must be a child of a Node2D actor")
	assert(_health_source != null, "WeaponControl requires an ActorHealth sibling node")
	assert(_equipment != null, "WeaponControl requires an ActorEquipment sibling node")
	_weapons = _equipment.current_weapons
	_equipment.weapons_changed.connect(_on_weapons_changed)
	var movement := _actor as ActorMovement
	if movement:
		movement.direction_changed.connect(_on_fallback_direction_changed)
	var detector := get_node_or_null("../Aim Detector") as ActorDetector
	if detector:
		detector.nearest_target_changed.connect(_on_aim_target_changed)
	var input := get_node_or_null("../PlayerInput") as PlayerInput
	if input:
		input.shoot_active_changed.connect(_on_shoot_active_changed)


func enable_fire() -> void:
	fire_enabled = true
	if require_aim_target:
		_firing = _aim_target != null and is_instance_valid(_aim_target)


func disable_fire() -> void:
	fire_enabled = false
	_firing = false


func _on_weapons_changed(active_weapons: Array[Weapon]) -> void:
	_weapons = active_weapons


func _on_fallback_direction_changed(direction: Vector2) -> void:
	_fallback_direction = direction


func _on_aim_target_changed(target: Node2D) -> void:
	_aim_target = target
	if require_aim_target:
		_firing = target != null and is_instance_valid(target)


func _on_shoot_active_changed(active: bool) -> void:
	_firing = active


func _physics_process(_delta: float) -> void:
	var target_position := _fallback_direction
	if _aim_target != null and is_instance_valid(_aim_target) and _aim_target.is_inside_tree():
		target_position = _aim_target.global_position - _actor.global_position
	aim_target_changed.emit(target_position)
	if stunned or not _firing or not fire_enabled or _weapons.is_empty():
		return
	if (
		require_aim_target
		and (_aim_target == null or not is_instance_valid(_aim_target) or not _aim_target.is_inside_tree())
	):
		return
	for weapon in _weapons:
		if not is_instance_valid(weapon):
			continue
		var bullets_count := weapon.shoot(_health_source)
		if bullets_count > 0 and haptic_feedback:
			Haptics.vibrate(weapon.fire_rate * 100.0, clampf(weapon.fire_rate * bullets_count, 0.1, 1.0))
