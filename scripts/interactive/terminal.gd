class_name Terminal extends Node2D

@export var loot_table: Array[TerminalLootEntry] = []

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


func roll_offer(
		category: TerminalLootEntry.Category,
		bet: TerminalLootEntry = null,
		owned_weapon_paths: PackedStringArray = PackedStringArray(),
		owned_passive_paths: PackedStringArray = PackedStringArray()
) -> TerminalLootEntry:
	var pool := _without_owned(entries_for_category(category), owned_weapon_paths, owned_passive_paths)
	if bet != null and category != TerminalLootEntry.Category.ACTIVE:
		var without_bet: Array[TerminalLootEntry] = []
		for entry in pool:
			if entry.reward_id == bet.reward_id:
				continue
			without_bet.append(entry)
		pool = without_bet
	_selected = WeightedPick.pick(pool, func(entry: TerminalLootEntry): return entry.item_weight) as TerminalLootEntry
	return _selected


func _without_owned(
		pool: Array[TerminalLootEntry],
		owned_weapon_paths: PackedStringArray,
		owned_passive_paths: PackedStringArray
) -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	for entry in pool:
		if entry == null:
			continue
		if entry.category == TerminalLootEntry.Category.WEAPON and entry.scene != null \
					and owned_weapon_paths.has(entry.scene.resource_path):
			continue
		if entry.category == TerminalLootEntry.Category.PASSIVE and entry.passive_scene != null \
					and owned_passive_paths.has(entry.passive_scene.resource_path):
			continue
		result.append(entry)
	return result


func claim_offer(offer: TerminalLootEntry, bet: TerminalLootEntry = null) -> bool:
	if offer == null or offer != _selected:
		return false
	GameEvents.emit_terminal_prize_granted(offer, bet)
	return true


const FREE_SPINS_PER_SPAWN := 3

var _free_spins_left := FREE_SPINS_PER_SPAWN


func consume_free_spin() -> bool:
	if _free_spins_left <= 0:
		return false
	_free_spins_left -= 1
	return true
