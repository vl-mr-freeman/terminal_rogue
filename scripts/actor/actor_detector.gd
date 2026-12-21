class_name ActorDetector
extends Area2D

signal nearest_target_changed(target: Node2D)

@export_flags_2d_physics var ray_cast_collision_mask: int = 1
@export var area_exceptions: Array[Area2D] = []
@export var body_exceptions: Array[CollisionObject2D] = []
@export var group_exceptions: Array[StringName] = []

var targets: Array[Node2D]:
        get:
                var result: Array[Node2D] = []
                for target in _targets:
                        # Цель могла быть освобождена между кадрами (не успела
                        # выйти из зоны): пропускаем, чтобы не трогать её поля.
                        if not is_instance_valid(target):
                                _targets.erase(target)
                                continue
                        if _is_target_acceptable(target):
                                result.append(target)
                return result

var nearest_target: Node2D:
        get:
                var nearest: Node2D = null
                var min_distance: float = INF
                for target in targets:
                        var distance := global_position.distance_to(target.global_position)
                        if distance < min_distance:
                                min_distance = distance
                                nearest = target
                return nearest

@onready var _ray_cast := RayCast2D.new()

var _targets: Array[Node2D] = []
var _last_nearest: Node2D = null


func _ready() -> void:
        _ray_cast.collision_mask = ray_cast_collision_mask
        _ray_cast.target_position = Vector2.ZERO
        _ray_cast.collide_with_areas = true
        for body in body_exceptions:
                _ray_cast.add_exception(body)
        add_child(_ray_cast)
        area_entered.connect(_on_area_entered)
        area_exited.connect(_on_area_exited)
        body_entered.connect(_on_body_entered)
        body_exited.connect(_on_body_exited)
        nearest_target_changed.emit.call_deferred(nearest_target)


func _physics_process(_delta: float) -> void:
        var nearest := nearest_target
        var nearest_valid := nearest != null and is_instance_valid(nearest)
        var last_valid := _last_nearest != null and is_instance_valid(_last_nearest)
        if nearest_valid != last_valid or nearest != _last_nearest:
                _last_nearest = nearest
                nearest_target_changed.emit(nearest)


func _is_target_acceptable(target: Node2D) -> bool:
        _ray_cast.target_position = _ray_cast.to_local(target.global_position)
        _ray_cast.force_raycast_update()
        var hit := _ray_cast.get_collider() as Node
        if hit == null:
                return true
        return _is_own_collider(hit, target)


func _is_own_collider(collider: Node, target: Node2D) -> bool:
        var current := collider
        while current != null:
                if current == target:
                        return true
                current = current.get_parent()
        return false


func _is_area_excepted(area: Area2D) -> bool:
        return area in area_exceptions


func _is_any_group_excepted(groups: Array[StringName]) -> bool:
        return groups.any(func(group): return group in group_exceptions)


func _on_area_entered(area: Area2D) -> void:
        if _is_area_excepted(area):
                return
        if _is_any_group_excepted(area.get_groups()):
                return
        _targets.append(area)


func _on_area_exited(area: Area2D) -> void:
        _targets.erase(area)


func _on_body_entered(body: Node2D) -> void:
        if _is_any_group_excepted(body.get_groups()):
                return
        _targets.append(body)


func _on_body_exited(body: Node2D) -> void:
        _targets.erase(body)
