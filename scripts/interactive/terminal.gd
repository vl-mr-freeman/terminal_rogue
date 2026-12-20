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


func roll_offer(category: TerminalLootEntry.Category, bet: TerminalLootEntry = null) -> TerminalLootEntry:
	var pool := entries_for_category(category)
	if bet != null and category != TerminalLootEntry.Category.ACTIVE:
		var without_bet: Array[TerminalLootEntry] = []
		for entry in pool:
			if entry.reward_id == bet.reward_id:
				continue
			without_bet.append(entry)
		pool = without_bet
	_selected = WeightedPick.pick(pool, func(entry: TerminalLootEntry): return entry.item_weight) as TerminalLootEntry
	return _selected


func claim_offer(offer: TerminalLootEntry, bet: TerminalLootEntry = null) -> bool:
	if offer == null or offer != _selected:
		return false
	GameEvents.emit_terminal_prize_granted(offer, bet)
	return true
