class_name PlayerLootApplier extends Node

@onready var _health: ActorHealth = $"../ActorHealth"
@onready var _equipment: ActorEquipment = $"../ActorEquipment"
@onready var _ability: ActorAbility = $"../ActorAbility"
@onready var _slot: PassiveSlot = $"../PassiveSlot"

func _ready() -> void:
	GameEvents.terminal_prize_granted.connect(_on_terminal_prize_granted)

func _on_terminal_prize_granted(offer: TerminalLootEntry, bet: TerminalLootEntry) -> void:
	match offer.category:
		TerminalLootEntry.Category.PASSIVE:
			_equip_passive(offer, bet)
		TerminalLootEntry.Category.ACTIVE:
			_ability.refill()
		_:
			_replace_weapon(offer, bet)

func _equip_passive(entry: TerminalLootEntry, bet: TerminalLootEntry) -> void:
	if entry.passive_scene == null:
		return
	_slot.equip_scene(entry.passive_scene, _slot.effect_for_entry(bet))

func _replace_weapon(offer: TerminalLootEntry, bet: TerminalLootEntry) -> bool:
	if offer.scene == null or _health.is_dead():
		return false
	var target := _weapon_for_entry(bet)
	if target == null:
		return _add_weapon(offer)
	var weapon := offer.scene.instantiate() as Weapon
	if weapon == null:
		return false
	get_tree().current_scene.add_child(weapon)
	if not _equipment.replace_weapon(target, weapon):
		weapon.queue_free()
		return false
	return true

func _add_weapon(offer: TerminalLootEntry) -> bool:
	if _equipment.weapon_count >= _equipment.max_weapons:
		return false
	var weapon := offer.scene.instantiate() as Weapon
	if weapon == null:
		return false
	get_tree().current_scene.add_child(weapon)
	_equipment.pickup_weapon(weapon)
	return true

func _weapon_for_entry(entry: TerminalLootEntry) -> Weapon:
	if entry == null or entry.scene == null:
		return null
	for weapon in _equipment.weapons:
		if is_instance_valid(weapon) and weapon.scene_path == entry.scene.resource_path:
			return weapon
	return null
