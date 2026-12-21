class_name PlayerLootApplier extends Node

@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _ability: ActorAbility = $"../ActorAbility"
@onready var _slot: PassiveSlot = $"../PassiveSlot"


const Category = TerminalLootEntry.Category
const Result = TerminalLootEntry.Result

# Экипировка хранит компактный список, а в терминале второе место может заполниться первым.
var _weapon_slots: Array[Weapon] = [null, null]


func _weapon_at(index: int) -> Weapon:
	for i in _weapon_slots.size():
		if not is_instance_valid(_weapon_slots[i]) or not _equipment.weapons.has(_weapon_slots[i]):
			_weapon_slots[i] = null
	for weapon in _equipment.weapons:
		if not _weapon_slots.has(weapon) and _weapon_slots.has(null):
			_weapon_slots[_weapon_slots.find(null)] = weapon
	return _weapon_slots[index]


func stake_id(category: TerminalLootEntry.Category, index: int) -> int:
	if not is_inside_tree() or get_parent().is_queued_for_deletion() or _health.is_dead():
		return -1
	match category:
		Category.WEAPON:
			if index >= 0 and index < mini(_equipment.max_weapons, _weapon_slots.size()):
				var weapon := _weapon_at(index)
				return weapon.get_instance_id() if weapon else 0
		Category.PASSIVE:
			return _slot.effect_id(index)
		Category.ACTIVE:
			return _ability.effect_id if index == 0 else -1
	return -1


func matches(category: TerminalLootEntry.Category, index: int, entry: TerminalLootEntry) -> bool:
	var id := stake_id(category, index)
	if not entry:
		return id == 0
	if id <= 0 or entry.category != category:
		return false
	match category:
		Category.WEAPON:
			return entry.scene != null and _weapon_at(index).scene_file_path == entry.scene.resource_path
		Category.PASSIVE:
			return entry.passive_scene != null and _slot.effect_at(index).scene_file_path == entry.passive_scene.resource_path
		Category.ACTIVE:
			return entry.reward_id == _ability.reward_id
	return false


func owns(entry: TerminalLootEntry) -> bool:
	return matches(entry.category, 0, entry) or matches(entry.category, 1, entry)


func grant_debug(entry: TerminalLootEntry, index := -1, expected_id := -1) -> bool:
	if _health.is_dead() or not entry or not entry.is_available():
		return false
	if entry.category == Category.ACTIVE:
		return _ability.equip_scene(entry.active_scene, entry.reward_id)
	if entry.category == Category.PASSIVE:
		if index >= 0:
			return _slot.equip_scene(entry.passive_scene, index, expected_id)
		for i in PassiveSlot.LIMIT:
			if _slot.effect_id(i) == 0:
				return _slot.equip_scene(entry.passive_scene, i, 0)
		return false
	if _equipment.weapon_count < _equipment.max_weapons:
		return _give_weapon(entry, null)
	for weapon in _equipment.current_weapons:
		if _equipment.weapons.has(weapon):
			return _give_weapon(entry, weapon, _weapon_slots.find(weapon))
	return false


func apply_offer(offer: TerminalLootEntry, bet: TerminalLootEntry, index: int, expected_id: int) -> TerminalLootEntry.Result:
	if not offer or not offer.is_available() or expected_id < 0:
		return Result.INVALID
	if stake_id(offer.category, index) != expected_id or not matches(offer.category, index, bet):
		return Result.INVALID
	if offer.category == Category.ACTIVE:
		if offer.reward_id == _ability.reward_id:
			return Result.REPEAT
		return Result.GRANTED if _ability.equip_scene(offer.active_scene, offer.reward_id) else Result.INVALID
	if owns(offer):
		return Result.INVALID
	if offer.category == Category.PASSIVE:
		return Result.GRANTED if _slot.equip_scene(offer.passive_scene, index, expected_id) else Result.INVALID
	return Result.GRANTED if _give_weapon(offer, _weapon_at(index), index) else Result.INVALID


func _give_weapon(entry: TerminalLootEntry, target: Weapon, index := -1) -> bool:
	if not entry.scene or (not target and _equipment.weapon_count >= _equipment.max_weapons):
		return false
	var instance := entry.scene.instantiate()
	var weapon := instance as Weapon
	if weapon == null:
		instance.free()
		return false
	if index >= 0:
		_weapon_slots[index] = weapon
	if target:
		if _equipment.replace_weapon(target, weapon):
			return true
	else:
		_equipment.pickup_weapon(weapon)
		if _equipment.weapons.has(weapon):
			return true
	if index >= 0:
		_weapon_slots[index] = target
	weapon.queue_free()
	return false
