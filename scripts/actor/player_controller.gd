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


var _input_locked := true


func _set_gameplay_locked(locked: bool) -> void:
	_input_locked = locked
	if locked:
		movement._direction = Vector2.ZERO


func _ready() -> void:
	GameEvents.gameplay_locked.connect(_set_gameplay_locked.bind(true))
	GameEvents.gameplay_unlocked.connect(_set_gameplay_locked.bind(false))
	equipment.max_weapons = 2
	GameEvents.room_generated.connect(_on_room_generated)


func _on_room_generated(_index: int, _center: Vector2, _points: Array[Vector2]) -> void:
	if not health.is_dead():
		restore_protection()


func _input(event: InputEvent) -> void:
	if _input_locked:
		return
	if event.is_action_pressed("equip"):
		_handle_equip_input()
	if event.is_action_pressed("ability") or Input.is_action_pressed("ability"):
		_try_activate_ability()


func _handle_equip_input() -> void:
	var target := weapon_detector.get_nearest_target()
	if target:
		var item := target.get_parent()
		if item is Weapon and item.is_pickable():
			_pickup_weapon(item)
			return
		if item is Terminal and not item.is_reward_claimed():
			_interact_with_terminal(item)
			return
	if equipment.weapon_count() > 1 and not ability.is_dual_fire_active():
		_switch_weapon()


func _pickup_weapon(weapon: Weapon) -> void:
	equipment.pickup_weapon(weapon)


func _interact_with_terminal(terminal: Terminal) -> void:
	terminal.interact()


func _switch_weapon() -> void:
	equipment.switch_to_next_weapon()


func _try_activate_ability() -> void:
	if ability.activate():
		_play_ability_sound()


func _process(_delta: float) -> void:
	if _input_locked:
		_update_animation(Vector2.ZERO)
		return
	var movement_direction := Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
	movement._direction = movement_direction
	var current_weapons: Array[Weapon] = equipment.get_current_weapons()
	_update_aim(movement_direction, current_weapons)
	_update_animation(movement_direction)
	_fire_weapons(current_weapons)


func _update_aim(movement_direction: Vector2, current_weapons: Array[Weapon]) -> void:
	if current_weapons.is_empty():
		return
	var target := aim_detector.get_nearest_target()
	if target:
		aimer.target_position = target.global_position - global_position
	else:
		aimer.target_position = movement_direction


func _update_animation(movement_direction: Vector2) -> void:
	animator.movement_blend_position = movement_direction


func _fire_weapons(current_weapons: Array[Weapon]) -> void:
	if Input.is_action_pressed("shoot") and not current_weapons.is_empty():
		for current_weapon in current_weapons:
			var bullets_count: int = current_weapon.shoot(health)
			_vibrate_for_shot(current_weapon, bullets_count)


func _vibrate_for_shot(current_weapon: Weapon, bullets_count: int) -> void:
	Input.vibrate_handheld(
		current_weapon.fire_rate * 100 * SaveLoad.get_vibration_strength(),
		clamp(current_weapon.fire_rate * bullets_count, 0.1, 1.0) * SaveLoad.get_vibration_strength()
	)


func restore_health() -> void:
	health.restore_health()


func restore_protection() -> void:
	health.restore_protection()
	_show_protection_recovery()


func _show_protection_recovery() -> void:
	effector_protection.appear()


func heal(healh: float = 0.0, protection: float = 0.0) -> void:
	_play_heal_sound()
	health.heal(healh, protection)


func _play_heal_sound() -> void:
	audio_stream_heal.pitch_scale = randf_range(0.75, 1.25)
	audio_stream_heal.play()


func _play_ability_sound() -> void:
	audio_stream_ability.pitch_scale = randf_range(0.75, 1.25)
	audio_stream_ability.play()


func _on_actor_health_after_take_damage(damage: float) -> void:
	_play_damage_sound()
	_vibrate_for_damage(damage)
	_update_damage_visuals()
	_shake_camera(damage)
	_update_protection_visibility()


func _play_damage_sound() -> void:
	if not audio_stream_bling.playing:
		audio_stream_bling.pitch_scale = randf_range(0.75, 1.25)
		audio_stream_bling.play()


func _vibrate_for_damage(damage: float) -> void:
	Input.vibrate_handheld(damage * 100.0 * SaveLoad.get_vibration_strength(), (damage / 2) * SaveLoad.get_vibration_strength())


func _update_damage_visuals() -> void:
	effector_health.glitch(health.get_health() / health.get_health_max())
	effector_protection.glitch(health.get_protection() / health.get_protection_max())


func _shake_camera(damage: float) -> void:
	camera_shake.shake(damage / 2)


func _update_protection_visibility() -> void:
	if not health.is_protected():
		effector_protection.disappear()
