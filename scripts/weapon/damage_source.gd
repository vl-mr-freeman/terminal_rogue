class_name DamageSource extends Area2D

signal hit(target: ActorHealth)

@export_group("Damage")
@export_range(0.0, 1000.0, 0.5) var damage := 10.0
@export_range(0.0, 1000.0, 0.5) var minimum_hp := 0.0
@export var allow_chain := true
@export var auto_apply := true
@export_range(0.0, 1.0, 0.01) var armor_pierce := 0.0
var source: ActorHealth

func _ready() -> void:
        area_entered.connect(_on_area_entered)
        body_entered.connect(_on_body_entered)

func burst() -> void:
        for area in get_overlapping_areas():
                _apply_to(ActorHealth.resolve(area))
        for body in get_overlapping_bodies():
                _apply_to(ActorHealth.resolve(body))

func _on_area_entered(area: Area2D) -> void:
        _try_damage(area)

func _on_body_entered(body: Node2D) -> void:
        _try_damage(body)

func _try_damage(node: Node2D) -> void:
        if not auto_apply:
                return
        _apply_to(ActorHealth.resolve(node))

func _apply_to(target: ActorHealth) -> void:
        if target == null or target.is_dead():
                return
        if target == source:
                return
        target.damage(damage, source, minimum_hp, allow_chain, armor_pierce)
        hit.emit(target)
