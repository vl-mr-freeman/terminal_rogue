class_name Bullet extends Node2D

@export var max_distance_range := Vector2(500, 800)
@export var speed_range := Vector2(500, 700)
@export_group("Effects")
@export var impact_effect: PackedScene
var _speed := 500.0
var _direction := Vector2.ZERO
var _max_distance := 750.0
var _distance_traveled := 0.0
var _source: ActorHealth
var _released := false

func initialize(direction: Vector2, source: ActorHealth = null) -> void:
        _source = source
        _direction = direction
        _speed = randf_range(speed_range.x, speed_range.y)
        _max_distance = randf_range(max_distance_range.x, max_distance_range.y)
        _distance_traveled = 0.0
        _released = false
        rotation = direction.angle()
        visible = true
        _process_mode_active(true)
        _configure_damage_sources()

func _physics_process(delta) -> void:
        var movement = _direction * _speed * delta
        position += movement
        _distance_traveled += movement.length()
        if _distance_traveled >= _max_distance:
                _on_damage(null)

func _on_damage(_damaged: Node2D) -> void:
        if _released:
                return
        _released = true
        _spawn_effect()
        despawn()

func _on_area_2d_body_entered(body: Node2D) -> void:
        if _source != null and ActorHealth.resolve(body) == _source:
                return
        _on_damage(body)

func _on_area_2d_area_entered(area: Area2D) -> void:
        if _source != null and ActorHealth.resolve(area) == _source:
                return
        _on_damage(area)

func despawn() -> void:
        set_physics_process(false)
        visible = false
        for child in get_children():
                if child is DamageSource:
                        (child as DamageSource).set_deferred(&"monitoring", false)
        BulletPool.release.call_deferred(self)

func _process_mode_active(active: bool) -> void:
        set_physics_process(active)
        for child in get_children():
                if child is DamageSource:
                        (child as DamageSource).monitoring = active

func _configure_damage_sources() -> void:
        for child in get_children():
                if child is DamageSource:
                        var damage_area := child as DamageSource
                        damage_area.source = _source

func _spawn_effect() -> void:
        if impact_effect == null:
                return
        var effect := impact_effect.instantiate() as Node2D
        var tree := get_tree()
        if tree == null or tree.current_scene == null:
                return
        var spawn_position := global_position
        tree.current_scene.add_child.call_deferred(effect)
        effect.set_deferred("global_position", spawn_position)
        effect.rotation = _direction.angle()
