class_name EnemyController extends Node2D

@onready var movement: ActorMovement = $"ActorMovement"
@onready var health: ActorHealth = $"ActorHealth"
@onready var navigation: TargetNavigation = $"NavigationAgent2D"
@onready var aimer: ActorAimer = $"ActorAimer"
@onready var equipment: ActorEquipment = $"ActorEquipment"
@onready var animator: ActorAnimator = $"AnimationTree"
@onready var aim_detector: ActorDetector = $"Aim Detector"
@onready var weapon_detector: ActorDetector = $"Weapon Detector"
@onready var effector: ActorEffector = $"ActorEffector"

func get_equipment() -> ActorEquipment:
        return equipment

var _static: bool = true

## Враг умирает: после первого смертельного удара его тело «глитчится»
## до исчезновения, но пули ещё могут прилететь. Флаг страхует от
## повторного enemy_killed (двойные очки) и повторных disappear-твинов.
var _dying := false

func _ready() -> void:
        var tween := effector.appear()
        if tween: await tween.finished
        _static = false

func _setup_movement_direction() -> void:
        if !navigation.is_navigation_finished():
                movement._direction = global_position.direction_to(navigation.get_next_path_position())
        else:
                movement._direction = Vector2.ZERO
        
func _setup_aimer_target_position() -> void:
        var aim_nearest_target = aim_detector.get_nearest_target()
        if aim_nearest_target:
                aimer.target_position = aim_nearest_target.global_position - global_position
        else:
                aimer.target_position = movement._direction
        
func _setup_animator_state():
        animator.movement_blend_position = movement._direction
        
func _process(_delta: float) -> void:
        if health.is_dead() or _static:
                movement._direction = Vector2.ZERO
                return
        
        _setup_movement_direction()
        _setup_aimer_target_position()
        _setup_animator_state()
        
        var current_weapons := equipment.get_current_weapons()
        var nearest_weapon := weapon_detector.get_nearest_target()
        if current_weapons.is_empty() and nearest_weapon:
                equipment.pickup_weapon(nearest_weapon.get_parent())
                
        if aim_detector.get_nearest_target() && !current_weapons.is_empty():
                for current_weapon in current_weapons:
                        current_weapon.shoot(health)

func _on_actor_health_after_take_damage(damage: float) -> void:
        if _dying:
                return
        effector.glitch(health._health_current / health._health_max)

        if health.is_dead():
                _dying = true
                # Факт «враг уничтожен» — для глобального счёта очков.
                GameEvents.enemy_killed.emit()
                if randf() >= 0.9:
                        var heal_scene = preload("res://scenes/weapon/heal.tscn").instantiate()
                        get_tree().current_scene.add_child.call_deferred(heal_scene)
                        heal_scene.global_position = global_position
                        
                var tween := effector.disappear()
                if tween: await tween.finished
                
                queue_free()
