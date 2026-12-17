class_name Terminal extends Node2D

const GROUP := &"terminal"
const WEAPON_CHANCE := 0.7

@export var loot_table: Array[TerminalLootEntry] = []
@onready var _interactive_area: Area2D = $"Area2D (Interactive)"

var _consumed := false
var _granting := false
var _entries: Array[TerminalLootEntry] = []
var _passive_ids: Dictionary = {}
var _selected: TerminalLootEntry


func _ready() -> void:
	add_to_group(GROUP)
	_entries.assign(loot_table)
	for id in RewardCatalog.PASSIVE_IDS:
		var entry := TerminalLootEntry.new()
		entry.icon = load("res://assets/sprites/abilities/passive_%s.png" % id) as Texture2D
		_entries.append(entry)
		_passive_ids[entry] = id


func interact() -> void:
	if _consumed or _granting:
		return
	var menu := get_tree().get_first_node_in_group("TerminalMenu") as TerminalMenu
	if menu:
		menu.open_for_terminal(self)


func is_reward_claimed() -> bool:
	return _consumed


func display_entries() -> Array[TerminalLootEntry]:
	return _entries.duplicate()


func current_offer() -> TerminalLootEntry:
	return _selected


func _find_player() -> PlayerController:
	for node in get_tree().get_nodes_in_group("Player"):
		if node is PlayerController and not node.is_queued_for_deletion():
			return node as PlayerController
	return null


func _passive() -> PassiveAbility:
	var player := _find_player()
	return player.get_node_or_null("PassiveAbility") as PassiveAbility if player else null


func _available(want_passive: bool) -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	if want_passive and _passive() == null:
		return result
	for entry in _entries:
		if entry == null or _passive_ids.has(entry) != want_passive:
			continue
		if not want_passive and entry.scene == null:
			continue
		result.append(entry)
	return result


func can_retry() -> bool:
	return not _consumed and not _granting and (not _available(false).is_empty() or not _available(true).is_empty())


func roll_offer() -> TerminalLootEntry:
	if not can_retry():
		return null
	var weapons := _available(false)
	var passives := _available(true)
	var pool := weapons
	if weapons.is_empty() or (not passives.is_empty() and randf() >= WEAPON_CHANCE):
		pool = passives
	_selected = pool.pick_random() as TerminalLootEntry
	return _selected


func grant_item(entry: TerminalLootEntry) -> bool:
	if _consumed or _granting or entry == null or entry != _selected:
		return false
	_granting = true
	var granted := _grant_to_player(entry)
	_granting = false
	if not granted:
		return false
	_consumed = true
	remove_from_group(GROUP)
	_interactive_area.monitorable = false
	_interactive_area.collision_layer = 0
	GameEvents.terminal_consumed.emit()
	MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME, false)
	return true


func _grant_to_player(entry: TerminalLootEntry) -> bool:
	if _passive_ids.has(entry):
		var passive := _passive()
		var passive_id: String = _passive_ids[entry]
		if passive == null or passive.current_passive_id == passive_id:
			return false
		return passive.apply_passive(passive_id)
	var player := _find_player()
	var world := get_tree().current_scene
	if not player or player.health.is_dead() or not world or player.equipment.max_weapons < 1:
		return false
	var node := entry.scene.instantiate()
	var weapon := node as Weapon
	if weapon == null:
		node.free()
		return false
	world.add_child(weapon)
	player.equipment.pickup_weapon(weapon)
	if not player.equipment.get_weapons().has(weapon):
		weapon.queue_free()
		return false
	return true
