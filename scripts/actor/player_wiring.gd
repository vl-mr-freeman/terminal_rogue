class_name PlayerWiring
extends Node2D
## Composition-root сцены игрока: ЕДИНСТВЕННОЕ место, где компоненты
## соединяются друг с другом. Компоненты (ActorMovement, PlayerInput,
## ActorHealth, WeaponControl, ActorAbility, PassiveAbility, GlitchEffector,
## Shake...) не знают друг о друге — здесь их сигналы подписываются,
## зависимости передаются через setup(), а мелкий фидбек (звук, вибрация,
## тряска камеры) живёт в обработчиках ниже.
##
## Логики «контроллера» здесь нет: обработчики — чистая коммутация.
##
## Звук: у сцены игрока нет ни одного AudioStreamPlayer2D. Эффекты играются
## позиционно через autoload Sfx.play_at() из точки события (global_position
## берётся у компонентов-Node2D, поэтому сам wiring тоже Node2D).

@onready var _movement: ActorMovement = $".."
@onready var _player_input: PlayerInput = $"../PlayerInput"
@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _aimer: ActorAimer = $"../ActorAimer"
@onready var _animator: ActorAnimator = $"../AnimationTree"
@onready var _aim_detector: ActorDetector = $"../Aim Detector"
@onready var _weapon_detector: ActorDetector = $"../Weapon Detector"
@onready var _weapon_control: WeaponControl = $"../WeaponControl"
@onready var _ability: ActorAbility = $"../ActorAbility"
@onready var _passive: PassiveAbility = $"../PassiveAbility"
@onready var _sprite_effector: GlitchEffector = $"../AnimatedSprite2D"
@onready var _shield_effector: GlitchEffector = $"../Shield"
@onready var _camera: Shake = $"../Camera2D"

## Звуки эффектов игрока (потоки вместо AudioStreamPlayer2D в сцене).
## Урон разделён по «куда пришёл»: по щиту (броня) или по здоровью —
## выбор потока в _on_damaged по protection_absorbed из сигнала ActorHealth.
const SFX_HURT_SHIELD := preload("res://assets/audio/player/player_hurt_shield.sfxr")
const SFX_HURT_HEALTH := preload("res://assets/audio/player/player_hurt_health.sfxr")
const SFX_SHIELD_BREAK := preload("res://assets/audio/player/player_shield_break.sfxr")
const SFX_HEAL := preload("res://assets/audio/player/heal.sfxr")
const SFX_ABILITY := preload("res://assets/audio/player/ability_start.sfxr")

var _protection_previous := 0.0


func _ready() -> void:
		# --- Связывание компонентов (кто кого слушает) ---
		_movement.direction_changed.connect(_animator.set_movement_direction)
		_movement.direction_changed.connect(_weapon_control.set_fallback_direction)

		_player_input.move_direction_changed.connect(_movement.set_direction)
		_player_input.shoot_active_changed.connect(_weapon_control.set_firing)
		_player_input.interact_pressed.connect(_on_interact_pressed)
		_player_input.ability_pressed.connect(_ability.activate)
		_ability.activated.connect(_on_ability_activated)

		_aim_detector.nearest_target_changed.connect(_weapon_control.set_aim_target)
		_equipment.weapons_changed.connect(_weapon_control.set_weapons)
		_weapon_control.aim_target_changed.connect(_aimer.set_target_position)
		_weapon_control.weapon_shot.connect(_on_weapon_shot)

		# --- Зависимости (setup только для чтения состояния компонентов) ---
		_weapon_control.setup(_health)
		_weapon_control.set_weapons(_equipment.get_current_weapons())
		_ability.setup(_equipment, _health)

		# --- Пассивные способности: сигналы наружу → в компоненты актора ---
		_passive.setup(_health, _movement, _equipment, _ability)
		_passive.speed_multiplier_changed.connect(_movement.set_speed_multiplier)
		_passive.outgoing_multiplier_changed.connect(_health.set_outgoing_multiplier)
		_passive.incoming_multiplier_changed.connect(_health.set_incoming_multiplier)
		_passive.heal_requested.connect(_health.heal)
		_passive.shield_restored.connect(_shield_effector.show_and_appear)

		# --- Здоровье → фидбек и эффекторы ---
		_health.health_changed.connect(_on_health_changed)
		_health.protection_changed.connect(_on_protection_changed)
		_health.damaged.connect(_on_damaged)
		_health.healed.connect(_on_healed)

		# --- Восстановление щита в новой комнате ---
		GameEvents.room_generated.connect(_on_room_generated)

		# Первичная синхронизация визуальных баз под текущее состояние.
		_sprite_effector.set_baseline(_health.health / _health.health_max)
		_protection_previous = _health.protection
		_shield_effector.set_baseline(_protection_previous / maxf(_health.protection_max, 0.001))
		if _protection_previous <= 0.0:
				_shield_effector.hide()


func _on_health_changed(current: float, max: float) -> void:
		_sprite_effector.set_baseline(current / max)


func _on_protection_changed(current: float, max: float) -> void:
		_shield_effector.set_baseline(current / maxf(max, 0.001))
		# Щит виден ровно тогда, когда есть броня.
		if current > 0.0 and _protection_previous <= 0.0:
				_shield_effector.show_and_appear()
		elif current <= 0.0 and _protection_previous > 0.0:
				_shield_effector.disappear()
				# Броня кончилась ИМЕННО сейчас: звук пробития щита.
				Sfx.play_at(SFX_SHIELD_BREAK, _health.global_position,
								Vector2(0.95, 1.05))
		_protection_previous = current


func _on_damaged(amount: float, protection_absorbed: float) -> void:
		# Всплеск глитча: временная просадка, возвращается к настоящему уровню.
		# Частые попадания складываются: накопленный спайк ещё не затух —
		# эффект усиливается сильнее.
		_sprite_effector.spike(amount / maxf(_health.health_max, 0.001))
		_shield_effector.spike(amount / maxf(_health.protection_max, 0.001))

		# Звук урона зависит от того, КУДА пришёл удар: разность входящего
		# урона и поглощённой щитом части дошла до здоровья — иначе весь урон
		# встал в броню (щит).
		if amount - protection_absorbed > 0.001:
				Sfx.play_at(SFX_HURT_HEALTH, _health.global_position,
								Vector2(0.90, 1.10))
		elif protection_absorbed > 0.0:
				Sfx.play_at(SFX_HURT_SHIELD, _health.global_position,
								Vector2(0.90, 1.10))

		Input.vibrate_handheld(
				amount * 100.0 * SaveLoad.get_vibration_strength(),
				(amount / 2) * SaveLoad.get_vibration_strength()
		)

		_camera.shake(amount / 2)


func _on_healed(health_amount: float, protection_amount: float) -> void:
		# Хил тоже всплеск: эффект временно усиливается и приходит
		# к текущему настоящему уровню показателя.
		_sprite_effector.spike(health_amount / maxf(_health.health_max, 0.001))
		_shield_effector.spike(protection_amount / maxf(_health.protection_max, 0.001))

		Sfx.play_at(SFX_HEAL, _health.global_position, Vector2(0.75, 1.25))


func _on_ability_activated() -> void:
		Sfx.play_at(SFX_ABILITY, _health.global_position, Vector2(0.75, 1.25))


func _on_weapon_shot(weapon: Weapon, bullets_count: int) -> void:
		Input.vibrate_handheld(
				weapon.fire_rate * 100 * SaveLoad.get_vibration_strength(),
				clampf(weapon.fire_rate * bullets_count, 0.1, 1.0) * SaveLoad.get_vibration_strength()
		)


func _on_interact_pressed() -> void:
		var target := _weapon_detector.get_nearest_target()
		if target:
				var item := target.get_parent()
				if item is Weapon and item.is_pickable():
						_equipment.pickup_weapon(item)
						return
				if item is Terminal and not item.is_reward_claimed():
						item.interact()
						return
		if _equipment.weapon_count() > 1 and not _ability.is_dual_fire_active():
				_equipment.switch_to_next_weapon()


func _on_room_generated(_index: int, _center: Vector2, _points: Array[Vector2]) -> void:
		if _health.is_dead():
				return
		_health.restore_protection()
		if _health.is_protected():
				_shield_effector.show_and_appear()
