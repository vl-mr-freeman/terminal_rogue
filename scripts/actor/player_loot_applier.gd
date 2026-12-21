class_name PlayerLootApplier extends Node

@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _ability: ActorAbility = $"../ActorAbility"
@onready var _slot: PassiveSlot = $"../PassiveSlot"

func grant_debug(entry: TerminalLootEntry) -> bool:
	if _health.is_dead() or entry == null:
		return false
	if entry.category == TerminalLootEntry.Category.ACTIVE:
		return _ability.equip_scene(entry.active_scene, entry.reward_id)
	if entry.category == TerminalLootEntry.Category.PASSIVE:
		return _slot.equip_scene(entry.passive_scene)
	if entry.category != TerminalLootEntry.Category.WEAPON or _equipment.max_weapons <= 0:
		return false
	if _equipment.weapon_count < _equipment.max_weapons:
		return _give_weapon(entry, null)
	for weapon in _equipment.current_weapons:
		if _equipment.weapons.has(weapon):
			return _give_weapon(entry, weapon)
	return false


# Идентификатор экземпляра отличает две копии одного оружия.
func stake_id(category: TerminalLootEntry.Category, index: int) -> int:
	match category:
		TerminalLootEntry.Category.WEAPON:
			if index >= 0 and index < _equipment.weapon_count:
				return _equipment.weapons[index].get_instance_id()
		TerminalLootEntry.Category.PASSIVE:
			return _slot.effect_id
		TerminalLootEntry.Category.ACTIVE:
			return _ability.effect_id
	return -1


func apply_offer(offer: TerminalLootEntry, bet: TerminalLootEntry, index: int, expected_id: int) -> TerminalLootEntry.Result:
	if _health.is_dead() or expected_id < 0 or stake_id(offer.category, index) != expected_id:
		return TerminalLootEntry.Result.INVALID
	match offer.category:
		TerminalLootEntry.Category.PASSIVE:
			if bet == null:
				if not _slot.effect_scene_path.is_empty():
					return TerminalLootEntry.Result.INVALID
			elif not bet.passive_scene or bet.passive_scene.resource_path != _slot.effect_scene_path:
				return TerminalLootEntry.Result.INVALID
			return TerminalLootEntry.Result.GRANTED if _slot.equip_scene(offer.passive_scene) else TerminalLootEntry.Result.INVALID
		TerminalLootEntry.Category.ACTIVE:
			if not bet or bet.reward_id != _ability.reward_id:
				return TerminalLootEntry.Result.INVALID
			if offer.reward_id == _ability.reward_id:
				return TerminalLootEntry.Result.REPEAT
			if _ability.equip_scene(offer.active_scene, offer.reward_id):
				return TerminalLootEntry.Result.GRANTED
			return TerminalLootEntry.Result.INVALID
		_:
			var target := _equipment.weapons[index]
			if not bet or not bet.scene or target.scene_path != bet.scene.resource_path:
				return TerminalLootEntry.Result.INVALID
			return TerminalLootEntry.Result.GRANTED if _give_weapon(offer, target) else TerminalLootEntry.Result.INVALID


func _give_weapon(entry: TerminalLootEntry, target: Weapon) -> bool:
	if not entry.scene:
		return false
	var instance := entry.scene.instantiate()
	var weapon := instance as Weapon
	if weapon == null:
		instance.free()
		return false
	if target:
		if _equipment.replace_weapon(target, weapon):
			return true
	else:
		_equipment.pickup_weapon(weapon)
		if _equipment.weapons.has(weapon):
			return true
	weapon.queue_free()
	return false
