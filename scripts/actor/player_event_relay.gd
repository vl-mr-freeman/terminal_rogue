class_name PlayerEventRelay extends Node
## Единственная точка, где состояние игрока превращается в глобальные события.
## Компоненты игрока (ActorHealth, ActorEquipment, ActorAbility, Weapon)
## не знают о UI, сейве и шинах; релей переводит их сигналы в PlayerEvents.
##
## Подписка на источники и первичное излучение — в _ready того же узла:
## к моменту _ready сцены игрока все его компоненты уже готовы.

@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _ability: ActorAbility = $"../ActorAbility"

var _bound_weapon: Weapon

func _ready() -> void:
		var passive: PassiveAbility = $"../PassiveAbility"
		passive.passive_changed.connect(PlayerEvents.passive_changed.emit)
		PlayerEvents.passive_changed.emit(passive.current_passive_id, passive.is_effect_active())
		_health.after_health_change.connect(_on_health_changed)
		_health.after_protection_change.connect(_on_protection_changed)
		_health.after_take_damage.connect(_on_take_damage)
		_equipment.weapons_changed.connect(_on_weapons_changed)
		_ability.charge_changed.connect(PlayerEvents.ability_charge_changed.emit)

		# Первичная синхронизация: подписчики (HUD, SaveFlow) получили
		# события раньше, чем игрок вообще появился — догоняем их сейчас.
		PlayerEvents.health_changed.emit(_health.get_health(), _health.get_health_max())
		PlayerEvents.protection_changed.emit(_health.get_protection(), _health.get_protection_max())
		PlayerEvents.ability_charge_changed.emit(_ability.get_charge(), ActorAbility.MAX_CHARGE)
		_on_weapons_changed()

func _on_health_changed(_previous: float, current: float, max: float) -> void:
		PlayerEvents.health_changed.emit(current, max)

func _on_protection_changed(_previous: float, current: float, max: float) -> void:
		PlayerEvents.protection_changed.emit(current, max)

func _on_take_damage(_damage: float) -> void:
		PlayerEvents.health_changed.emit(_health.get_health(), _health.get_health_max())
		PlayerEvents.protection_changed.emit(_health.get_protection(), _health.get_protection_max())
		if _health.is_dead():
				PlayerEvents.died.emit()

func _on_weapons_changed() -> void:
		var weapons := _equipment.get_current_weapons()
		_rebind_weapon(weapons[0] if not weapons.is_empty() else null)

		var paths: Array[String] = []
		for weapon in _equipment.get_weapons():
				paths.append(weapon.scene_path)
		PlayerEvents.weapons_changed.emit(paths)

func _rebind_weapon(weapon: Weapon) -> void:
		if _bound_weapon and is_instance_valid(_bound_weapon):
				_bound_weapon.ammo_changed.disconnect(_on_weapon_ammo_changed)
				_bound_weapon.reload_started.disconnect(_on_weapon_reload_started)
				_bound_weapon.reload_finished.disconnect(_on_weapon_reload_finished)
				_bound_weapon.reload_timing_changed.disconnect(_sync_reload)

		_bound_weapon = weapon
		PlayerEvents.reload_timing_changed.emit(0.0, 0.0)

		if weapon:
				weapon.ammo_changed.connect(_on_weapon_ammo_changed)
				weapon.reload_started.connect(_on_weapon_reload_started)
				weapon.reload_finished.connect(_on_weapon_reload_finished)
				weapon.reload_timing_changed.connect(_sync_reload)
				PlayerEvents.ammo_changed.emit(weapon.get_ammo(), weapon.ammo)
				_sync_reload()
		else:
				PlayerEvents.ammo_changed.emit(0, 0)

func _on_weapon_ammo_changed(current: int, max: int) -> void:
		PlayerEvents.ammo_changed.emit(current, max)

func _on_weapon_reload_started(duration: float) -> void:
		PlayerEvents.reload_started.emit(duration)

func _on_weapon_reload_finished() -> void:
		PlayerEvents.reload_finished.emit()
		PlayerEvents.ammo_changed.emit(_bound_weapon.get_ammo(), _bound_weapon.ammo)

func _sync_reload() -> void:
		PlayerEvents.reload_timing_changed.emit(_bound_weapon.get_reload_duration(), _bound_weapon.get_reload_remaining())
