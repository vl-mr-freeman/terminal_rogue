class_name Terminal extends Node2D

@export var loot_table: Array[TerminalLootEntry] = []

## Синий, фиолетовый, красный, жёлтый. Каждый уровень участвует один раз.
@export_group("Rarity weights")
@export var weapon_weights := Vector4(55, 27, 13, 5)
@export var passive_weights := Vector4(55, 27, 13, 5)
@export var active_weights := Vector4(55, 27, 13, 5)

const FREE_SPINS_PER_SPAWN := 3
var spins_left := FREE_SPINS_PER_SPAWN
var _started := false
var _category: TerminalLootEntry.Category
var _bet: TerminalLootEntry
var _slot_index := -1
var _stake_id := -1
var _recipient: PlayerLootApplier

var highlighted := false:
	get:
		return _highlighted
	set(value):
		_highlighted = value
		if _outline_sprite:
			_outline_sprite.visible = value

@onready var _outline_sprite: Sprite2D = $"Sprite2D (Terminal)/Sprite2D (Outline)"

var _entries: Array[TerminalLootEntry] = []
var _selected: TerminalLootEntry
var _highlighted := false


func _ready() -> void:
	assert(not loot_table.is_empty(), "Terminal: loot_table is not assigned in the editor")
	_entries.assign(loot_table)


func interact() -> void:
	highlighted = false
	GameEvents.emit_terminal_requested(self)


func entries_for_category(category: TerminalLootEntry.Category) -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	for entry in _entries:
		if entry == null or entry.category != category:
			continue
		if entry.is_available():
			result.append(entry)
	return result


func cancel_offer() -> void:
	_started = false
	_selected = null
	_recipient = null
	_bet = null
	_slot_index = -1
	_stake_id = -1


func roll_offer(category: TerminalLootEntry.Category, bet: TerminalLootEntry = null,
		index := -1, recipient: PlayerLootApplier = null) -> TerminalLootEntry:
	if _selected or spins_left <= 0 or not is_instance_valid(recipient):
		return null
	if not recipient.matches(category, index, bet):
		return null
	if category < 0 or category > TerminalLootEntry.Category.ACTIVE:
		return null
	if bet and (bet.category != category or not loot_table.has(bet)):
		return null
	var weights: Vector4 = [weapon_weights, passive_weights, active_weights][category]
	var groups := {}
	for entry in entries_for_category(category):
		if category != TerminalLootEntry.Category.ACTIVE and recipient.owns(entry):
			continue
		var tier := entry.rarity.tier
		if not is_finite(weights[tier]) or weights[tier] <= 0.0:
			continue
		if not groups.has(tier):
			groups[tier] = []
		groups[tier].append(entry)
	if groups.is_empty():
		return null
	var level: int = WeightedPick.pick(groups.keys(), func(i: int): return weights[i])
	_selected = WeightedPick.pick(groups[level], func(entry: TerminalLootEntry): return entry.item_weight) as TerminalLootEntry
	_bet = bet
	_slot_index = index
	_recipient = recipient
	_category = category
	_stake_id = recipient.stake_id(category, index)
	return _selected


func start_spin(offer: TerminalLootEntry) -> bool:
	if not offer or offer != _selected or _started or spins_left <= 0:
		return false
	_started = true
	spins_left -= 1
	return true


func claim_offer(offer: TerminalLootEntry, bet: TerminalLootEntry = null, index := -1) -> TerminalLootEntry.Result:
	var recipient := _recipient
	var expected_id := _stake_id
	var matches := _started and offer != null and offer.category == _category and loot_table.has(offer) and offer == _selected and bet == _bet and index == _slot_index
	cancel_offer()
	if is_queued_for_deletion() or not matches or not is_instance_valid(recipient) or not offer.is_available():
		return TerminalLootEntry.Result.INVALID
	var result := recipient.apply_offer(offer, bet, index, expected_id)
	if result == TerminalLootEntry.Result.GRANTED:
		GameEvents.emit_terminal_prize_granted(offer, bet)
	return result
