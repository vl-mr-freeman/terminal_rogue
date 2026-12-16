class_name PlayerController extends Node2D

@onready var movement: ActorMovement = $"ActorMovement"
@onready var health: ActorHealth = $"ActorHealth"
@onready var equipment: ActorEquipment = $"ActorEquipment"
@onready var aimer: ActorAimer = $"ActorAimer"
@onready var animator: ActorAnimator = $"AnimationTree"
@onready var aim_detector: ActorDetector = $"Aim Detector"
@onready var weapon_detector: ActorDetector = $"Weapon Detector"
@onready var sprite: AnimatedSprite2D = $"AnimatedSprite2D"
@onready var camera: Camera2D = $"Camera2D"
@onready var effector_health: ActorEffector = $"ActorEffector (Health)"
@onready var effector_protection: ActorEffector = $"ActorEffector (Protection)"
@onready var camera_shake: ActorShake = $"ActorShake"
@onready var ability: ActorAbility = $"ActorAbility"
@onready var audio_stream_heal: AudioStreamPlayer2D = $"AudioStreamPlayer2D (Heal)"
@onready var audio_stream_ability: AudioStreamPlayer2D = $"AudioStreamPlayer2D (Ability)"
@onready var audio_stream_bling: AudioStreamPlayer2D = $"AudioStreamPlayer2D (Bling)"

## Инпут заблокирован, пока открыт menu_main (сигналы gameplay_locked /
## gameplay_unlocked). По умолчанию true: игрок спавнится позже сигнала,
## поэтому стартовое состояние — заблокирован.
var _input_locked := true

func _ready() -> void:
                GameEvents.gameplay_locked.connect(_on_gameplay_locked)
                GameEvents.gameplay_unlocked.connect(_on_gameplay_unlocked)

func _on_gameplay_locked() -> void:
                _input_locked = true
                if movement != null:
                                movement._direction = Vector2.ZERO

func _on_gameplay_unlocked() -> void:
                _input_locked = false

func _setup_movement_direction() -> void:
                if _input_locked:
                                movement._direction = Vector2.ZERO
                                return
                movement._direction = Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()

func _setup_aimer_target_position() -> void:
                var current_weapons = equipment.get_current_weapons()
                if !current_weapons.is_empty():
                                var aim_nearest_target = aim_detector.get_nearest_target()
                                if aim_nearest_target:
                                                aimer.target_position = aim_nearest_target.global_position - global_position
                                else:
                                                aimer.target_position = movement._direction

func _setup_animator_state() -> void:
                animator.movement_blend_position = movement._direction

func _input(event: InputEvent) -> void:
                if _input_locked:
                                return
                if event.is_action_pressed("equip"):
                                var nearest_target = weapon_detector.get_nearest_target()
                                if nearest_target:
                                        nearest_target = nearest_target.get_parent()
                                        if nearest_target is Weapon:
                                                equipment.pickup_weapon(nearest_target)
                                        elif nearest_target is Terminal:
                                                nearest_target.interact()
                                        else:
                                                equipment.switch_to_next_weapon()

                if Input.is_action_pressed("ability"):
                                var activate := ability.activate()
                                if activate:
                                                audio_stream_ability.pitch_scale = randf_range(0.75, 1.25)
                                                audio_stream_ability.play()

func _process(_delta: float) -> void:
                _setup_movement_direction()
                _setup_animator_state()
                if _input_locked:
                                return
                _setup_aimer_target_position()

                var current_weapons = equipment.get_current_weapons()
                if Input.is_action_pressed("shoot") && !current_weapons.is_empty():
                                for current_weapon in current_weapons:
                                                var bullets_count = current_weapon.shoot()
                                                Input.vibrate_handheld(
                                                                current_weapon.fire_rate * 100 * SaveLoad.get_vibration_strength(),
                                                                clamp(current_weapon.fire_rate * bullets_count, 0.1, 1.0) * SaveLoad.get_vibration_strength()
                                                )

func restore_health() -> void:
                health.restore_health()

func restore_protection() -> void:
                health.restore_protection()
                effector_protection.appear()

func heal(healh: float = 0.0, protection: float = 0.0) -> void:
                audio_stream_heal.pitch_scale = randf_range(0.75, 1.25)
                audio_stream_heal.play()
                health.heal(healh, protection)


func _on_actor_health_after_take_damage(damage: float) -> void:
                if !audio_stream_bling.playing:
                                audio_stream_bling.pitch_scale = randf_range(0.75, 1.25)
                                audio_stream_bling.play()
                Input.vibrate_handheld(damage * 100.0 * SaveLoad.get_vibration_strength(), (damage / 2) * SaveLoad.get_vibration_strength())
                effector_health.glitch(health.get_health() / health.get_health_max())
                effector_protection.glitch(health.get_protection() / health.get_protection_max())
                camera_shake.shake(damage / 2)

                if not health.is_protected():
                                effector_protection.disappear()
