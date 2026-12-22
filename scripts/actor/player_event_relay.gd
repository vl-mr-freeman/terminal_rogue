class_name PlayerEventRelay extends Node

@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _ability: ActorAbility = $"../ActorAbility"
@onready var _slot: PassiveSlot = $"../PassiveSlot"
@onready var _debuff_slot: DebuffSlot = get_node_or_null("../DebuffSlot")

var _restoring := false
var _bound_weapon: Weapon


func _ready() -> void:
	_slot.effects_changed.connect(_on_effects_changed)
	if _debuff_slot:
		_debuff_slot.debuffs_changed.connect(_on_debuffs_changed)
	_health.health_changed.connect(_on_health_changed)
	_health.protection_changed.connect(_on_protection_changed)
	_health.died.connect(_on_player_died)
	_equipment.weapons_changed.connect(_on_weapons_changed)
	_ability.effect_changed.connect(PlayerEvents.ability_changed.emit)
	_ability.charge_changed.connect(PlayerEvents.emit_ability_charge_changed)
	GameEvents.room_generated.connect(_on_room_generated)
	PlayerEvents.run_restored.connect(_on_run_restored)
	_on_effects_changed(_slot.effects())
	if _debuff_slot:
		_on_debuffs_changed(_debuff_slot.active_debuffs())
	else:
		PlayerEvents.emit_debuffs_changed([])
	PlayerEvents.emit_health_changed(_health.health, _health.health_max)
	PlayerEvents.emit_protection_changed(_health.protection, _health.protection_max)
	PlayerEvents.ability_changed.emit(_ability.reward_id, _ability.icon)
	PlayerEvents.emit_ability_charge_changed(_ability.charge, ActorAbility.MAX_CHARGE)
	_on_weapons_changed(_equipment.current_weapons)


func _on_health_changed(current: float, max_value: float) -> void:
	PlayerEvents.emit_health_changed(current, max_value)


func _on_protection_changed(current: float, max_value: float) -> void:
	PlayerEvents.emit_protection_changed(current, max_value)


func _on_player_died(_source: ActorHealth, _allow_chain: bool) -> void:
	PlayerEvents.emit_debuffs_changed([])
	PlayerEvents.emit_died()


func _on_room_generated(_index: int, _center: Vector2, _points: Array[Vector2]) -> void:
	if not _health.is_dead():
		_health.restore_protection()


func _on_run_restored(health: float, weapon_paths: PackedStringArray, passive_paths: PackedStringArray) -> void:
	if health > 0.0 and not _health.is_dead():
		_health.health = health
	_restoring = true
	_equipment.clear_weapons()
	for path in weapon_paths:
		var weapon := _instantiate_weapon(path)
		if weapon != null:
			_equipment.pickup_weapon(weapon)
	_slot.restore(passive_paths)
	_restoring = false
	_report_inventory()


func _instantiate_weapon(path: String) -> Weapon:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var weapon := scene.instantiate() as Weapon
	if weapon == null:
		return null
	get_tree().current_scene.add_child(weapon)
	return weapon


func _on_weapons_changed(active_weapons: Array[Weapon]) -> void:
	_rebind_weapon(active_weapons[0] if not active_weapons.is_empty() else null)
	_report_inventory()


func _on_effects_changed(effects: Array[PassiveEffect]) -> void:
	PlayerEvents.emit_passives_changed(effects)
	_report_inventory()


func _on_debuffs_changed(active: Array[DebuffEffect]) -> void:
	PlayerEvents.emit_debuffs_changed(active if not _health.is_dead() else [])


func _exit_tree() -> void:
	PlayerEvents.emit_debuffs_changed([])


func _report_inventory() -> void:
	if _restoring:
		return
	var paths := PackedStringArray()
	for weapon in _equipment.weapons:
		if is_instance_valid(weapon):
			paths.append(weapon.scene_path)
	var passive_paths := PackedStringArray()
	for effect in _slot.effects():
		if is_instance_valid(effect) and not effect.scene_file_path.is_empty():
			passive_paths.append(effect.scene_file_path)
	PlayerEvents.emit_inventory_reported(paths, passive_paths, _ability != null)


func _rebind_weapon(weapon: Weapon) -> void:
	if _bound_weapon and is_instance_valid(_bound_weapon):
		_bound_weapon.ammo_changed.disconnect(_on_weapon_ammo_changed)
		_bound_weapon.reload_started.disconnect(_on_weapon_reload_started)
		_bound_weapon.reload_finished.disconnect(_on_weapon_reload_finished)
		_bound_weapon.reload_timing_changed.disconnect(_sync_reload)
	_bound_weapon = weapon
	PlayerEvents.emit_reload_timing_changed(0.0, 0.0)
	if weapon:
		PlayerEvents.emit_ammo_changed(weapon.get_ammo(), weapon.ammo)
		weapon.ammo_changed.connect(_on_weapon_ammo_changed)
		weapon.reload_started.connect(_on_weapon_reload_started)
		weapon.reload_finished.connect(_on_weapon_reload_finished)
		weapon.reload_timing_changed.connect(_sync_reload)
		_sync_reload()
	else:
		PlayerEvents.emit_ammo_changed(0, 0)


func _on_weapon_ammo_changed(current: int, max_value: int) -> void:
	PlayerEvents.emit_ammo_changed(current, max_value)


func _on_weapon_reload_started(duration: float) -> void:
	PlayerEvents.emit_reload_started(duration)


func _on_weapon_reload_finished() -> void:
	PlayerEvents.emit_reload_finished()


func _sync_reload() -> void:
	PlayerEvents.emit_reload_timing_changed(_bound_weapon.get_reload_duration(), _bound_weapon.get_reload_remaining())
