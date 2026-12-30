class_name Terminal extends Node2D

@export var loot_table: Array[TerminalLootEntry] = []

## Синий, фиолетовый, красный, жёлтый. Каждый уровень участвует один раз.
@export_group("Rarity weights")
@export var weapon_weights := Vector4(55, 27, 13, 5)
@export var passive_weights := Vector4(55, 27, 13, 5)
@export var active_weights := Vector4(55, 27, 13, 5)

const FREE_SPINS_PER_SPAWN := 3
var spins_left := FREE_SPINS_PER_SPAWN

# Активные ставки (roll_offer -> start_spin -> claim_offer). Список, а не
# одно поле: игрок может крутить несколько колёс одновременно.
var _offers: Array[Dictionary] = []
var _entries: Array[TerminalLootEntry] = []
var _highlighted := false

var highlighted := false:
        get:
                return _highlighted
        set(value):
                _highlighted = value
                if _outline_sprite:
                        _outline_sprite.visible = value

@onready var _outline_sprite: Sprite2D = $"Sprite2D (Terminal)/Sprite2D (Outline)"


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


func cancel_offer(offer: TerminalLootEntry = null) -> void:
        # Без аргумента снимает все ставки; с аргументом - только одну.
        if offer == null:
                _offers.clear()
                return
        for i in range(_offers.size() - 1, -1, -1):
                if _offers[i].offer == offer:
                        _offers.remove_at(i)


func roll_offer(category: TerminalLootEntry.Category, bet: TerminalLootEntry = null,
                index := -1, recipient: PlayerLootApplier = null) -> TerminalLootEntry:
        if spins_left <= 0 or not is_instance_valid(recipient):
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
        var picked := WeightedPick.pick(groups[level], func(entry: TerminalLootEntry): return entry.item_weight) as TerminalLootEntry
        # Ставка регистрируется сразу, становится активной после start_spin.
        _offers.append({
                offer = picked,
                bet = bet,
                index = index,
                category = category,
                stake_id = recipient.stake_id(category, index),
                recipient = recipient,
                started = false,
        })
        return picked


func start_spin(offer: TerminalLootEntry) -> bool:
        if not offer or spins_left <= 0:
                return false
        for record in _offers:
                if record.offer == offer and not record.started:
                        record.started = true
                        spins_left -= 1
                        return true
        return false


func claim_offer(offer: TerminalLootEntry, bet: TerminalLootEntry = null, index := -1) -> TerminalLootEntry.Result:
        var record := _pop_record(offer, bet, index)
        if record.is_empty() or is_queued_for_deletion():
                return TerminalLootEntry.Result.INVALID
        var recipient: PlayerLootApplier = record.recipient
        var expected_id: int = record.stake_id
        if not is_instance_valid(recipient) or not offer.is_available():
                return TerminalLootEntry.Result.INVALID
        var result := recipient.apply_offer(offer, bet, index, expected_id)
        if result == TerminalLootEntry.Result.GRANTED:
                GameEvents.emit_terminal_prize_granted(offer, bet)
        return result


func _pop_record(offer: TerminalLootEntry, bet: TerminalLootEntry, index: int) -> Dictionary:
        for i in range(_offers.size()):
                var record: Dictionary = _offers[i]
                if record.offer == offer and record.bet == bet and record.index == index and record.started:
                        _offers.remove_at(i)
                        return record
        return {}
