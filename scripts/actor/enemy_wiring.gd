class_name EnemyWiring
extends Node2D
## Composition-root сцены врага: ЕДИНСТВЕННОЕ место, где компоненты
## соединяются. Кластеры:
##   «куда идти»  — Aim Detector → TargetNavigation → ActorMovement;
##   «огонь»      — Aim Detector → WeaponControl → Weapon;
##   «жизнь»      — ActorHealth → эффектор появления/смерти, дроп хила,
##                  щит ↔ настоящая броня.
## Логики контроллера здесь нет — только коммутация и короткие обработчики.

@onready var _movement: ActorMovement = $".."
@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _navigation: TargetNavigation = $"../NavigationAgent2D"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _animator: ActorAnimator = $"../AnimationTree"
@onready var _aim_detector: ActorDetector = $"../Aim Detector"
@onready var _weapon_detector: ActorDetector = $"../Weapon Detector"
@onready var _weapon_control: WeaponControl = $"../WeaponControl"
@onready var _sprite_effector: GlitchEffector = $"../AnimatedSprite2D"
@onready var _shield_effector: GlitchEffector = get_node_or_null("../Shield") as GlitchEffector

## Враг неактивен, пока «проявляется» из глитчей при спавне.
var _active := false
## Враг умирает: тело «глитчится» до исчезновения — движение и огонь выключены.
var _dying := false
## Предыдущее значение брони — для видимости щита (есть броня — щит виден).
var _shield_protection_previous := 0.0

## Звуки врага (потоки, играются позиционно через autoload Sfx.play_at
## из точки события — как у игрока, без AudioStreamPlayer2D в сцене).
## Попадания разделены: по щиту (броня) или по здоровью — выбор в _on_damaged
## по protection_absorbed из сигнала ActorHealth.
const SFX_SPAWN := preload("res://assets/audio/enemy/enemy_spawn.sfxr")
const SFX_DIE := preload("res://assets/audio/enemy/enemy_die.sfxr")
const SFX_HIT_SHIELD := preload("res://assets/audio/enemy/enemy_hit_shield.sfxr")
const SFX_HIT_HEALTH := preload("res://assets/audio/enemy/enemy_hit_health.sfxr")
const SFX_SHIELD_BREAK := preload("res://assets/audio/enemy/enemy_shield_break.sfxr")


func _ready() -> void:
				# --- Связывание компонентов (кто кого слушает) ---
				_navigation.move_direction_changed.connect(_on_navigation_direction)
				_navigation.move_direction_changed.connect(_weapon_control.set_fallback_direction)
				_movement.direction_changed.connect(_animator.set_movement_direction)

				_aim_detector.nearest_target_changed.connect(_on_aim_target_changed)
				_weapon_detector.nearest_target_changed.connect(_on_weapon_target_changed)
				_equipment.weapons_changed.connect(_weapon_control.set_weapons)
				_weapon_control.aim_target_changed.connect($"../ActorAimer".set_target_position)

				# --- Зависимости ---
				_weapon_control.setup(_health)
				_weapon_control.set_weapons(_equipment.get_current_weapons())

				# --- Жизнь и смерть ---
				_health.health_changed.connect(_on_health_changed)
				_health.damaged.connect(_on_damaged)
				_health.died.connect(_on_died)

				# Первичная база глитча под текущее здоровье.
				_sprite_effector.set_baseline(_health.health / _health.health_max)

				# Щит связан с настоящей бронёй: брони нет — щит скрыт.
				if _shield_effector:
								_health.protection_changed.connect(_on_protection_changed)
								_shield_effector.set_baseline(_health.protection / maxf(_health.protection_max, 0.001))
								_shield_protection_previous = _health.protection
								if not _health.is_protected():
												_shield_effector.hide()

				# Проявление при спавне: враги стоят, пока эффект не доиграл.
				# Рождение врага — звук материализации из точки спавна.
				Sfx.play_at(SFX_SPAWN, _movement.global_position,
								Vector2(0.95, 1.05))
				var tween := _sprite_effector.appear()
				if tween:
								await tween.finished
				_active = true
				# Детекторы могли найти цель раньше, чем враг стал активен — уточняем.
				_on_aim_target_changed(_aim_detector.get_nearest_target())
				_on_weapon_target_changed(_weapon_detector.get_nearest_target())


func _on_navigation_direction(direction: Vector2) -> void:
				_movement.set_direction(direction if (_active and not _dying) else Vector2.ZERO)


func _on_aim_target_changed(target: Node2D) -> void:
				# «Куда идти»: цель движения навигации. «Куда стрелять»: цель прицела.
				_navigation.set_target_node(target)
				_weapon_control.set_aim_target(target)
				_weapon_control.set_firing(_active and target != null)


func _on_weapon_target_changed(target: Node2D) -> void:
				if not _active:
								return
				# Безоружный враг подбирает ближайшее оружие.
				if _equipment.weapon_count() == 0 and target:
								var weapon := target.get_parent()
								if weapon is Weapon and weapon.is_pickable():
												_equipment.pickup_weapon(weapon)


func _on_health_changed(current: float, max: float) -> void:
				_sprite_effector.set_baseline(current / max)


func _on_protection_changed(current: float, max: float) -> void:
				_shield_effector.set_baseline(current / maxf(max, 0.001))
				if current > 0.0 and _shield_protection_previous <= 0.0:
								_shield_effector.show_and_appear()
				elif current <= 0.0 and _shield_protection_previous > 0.0:
								_shield_effector.disappear()
								# Броня кончилась ИМЕННО сейчас: звук пробития щита.
								Sfx.play_at(SFX_SHIELD_BREAK, _health.global_position,
												Vector2(0.95, 1.05))
				_shield_protection_previous = current


func _on_damaged(amount: float, protection_absorbed: float) -> void:
				# Всплеск глитча при попадании: временно сильнее, затем — к базе.
				_sprite_effector.spike(amount / maxf(_health.health_max, 0.001))

				# Звук попадания зависит от того, КУДА пришёл удар: разность
				# входящего урона и поглощённой щитом части дошла до здоровья —
				# шлепок по корпусу, иначе весь урон встал в броню — «дзынь».
				if amount - protection_absorbed > 0.001:
								Sfx.play_at(SFX_HIT_HEALTH, _health.global_position,
												Vector2(0.90, 1.10))
				elif protection_absorbed > 0.0:
								Sfx.play_at(SFX_HIT_SHIELD, _health.global_position,
												Vector2(0.90, 1.10))


func _on_died(_source: ActorHealth, _allow_chain: bool) -> void:
				if _dying:
								return
				_dying = true
				# Факт «враг уничтожен» — для глобального счёта очков.
				GameEvents.enemy_killed.emit()
				# Смерть врага — глитч-затухание из точки тела.
				Sfx.play_at(SFX_DIE, _movement.global_position,
								Vector2(0.95, 1.05))
				_weapon_control.set_firing(false)
				_movement.set_direction(Vector2.ZERO)

				if randf() >= 0.9:
								var heal_scene := preload("res://scenes/weapon/heal.tscn").instantiate()
								get_tree().current_scene.add_child.call_deferred(heal_scene)
								heal_scene.global_position = _movement.global_position

				var tween := _sprite_effector.disappear()
				if tween:
								await tween.finished
				_movement.queue_free()
