class_name DamageSource extends Area2D

signal hit(target: ActorHealth)

@export_group("Damage")
@export_range(0.0, 1000.0, 0.5) var damage := 10.0
@export_range(0.0, 1000.0, 0.5) var minimum_hp := 0.0

@export var allow_chain := true
@export var auto_apply := true

var source: ActorHealth

func _ready() -> void:
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)

func burst() -> void:
	for area in get_overlapping_areas():
			_apply_to(_resolve_health(area))
	for body in get_overlapping_bodies():
			_apply_to(_resolve_health(body))


func _on_area_entered(area: Area2D) -> void:
	_try_damage(area)


func _on_body_entered(body: Node2D) -> void:
	_try_damage(body)

func _try_damage(node: Node2D) -> void:
	if not auto_apply:
			return
	_apply_to(_resolve_health(node))


func _apply_to(target: ActorHealth) -> void:
	if target == null or target.is_dead():
			return
	target.damage(damage, source, minimum_hp, allow_chain)
	hit.emit(target)

func _resolve_health(node: Node2D) -> ActorHealth:
	if node is ActorHealth:
		return node

	if node is Node and node.has_node("ActorHealth"):
		return node.get_node("ActorHealth") as ActorHealth

	var parent := node.get_parent()
	if parent and parent.has_node("ActorHealth"):
		return parent.get_node("ActorHealth") as ActorHealth

	return null
