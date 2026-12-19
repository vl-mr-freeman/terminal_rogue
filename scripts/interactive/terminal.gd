class_name Terminal extends Node2D

const GROUP := &"terminal"
const RewardProfile := preload("res://scripts/interactive/terminal_reward_profile.gd")

@export var reward_profile: RewardProfile = RewardProfile.new()
@export var loot_table: Array[TerminalLootEntry] = []
@onready var _interactive_area: Area2D = $"Area2D (Interactive)"

var _consumed := false
var _granting := false
var _entries: Array[TerminalLootEntry] = []
var _selected: TerminalLootEntry


func _ready() -> void:
	add_to_group(GROUP)
	_entries.assign(loot_table)


func interact() -> void:
	if _consumed or _granting:
		return
	var menu := get_tree().get_first_node_in_group("TerminalMenu") as TerminalMenu
	if menu:
		menu.open_for_terminal(self)


func is_reward_claimed() -> bool:
	return _consumed


func display_entries() -> Array[TerminalLootEntry]:
	return _available()


func current_offer() -> TerminalLootEntry:
	return _selected


func _find_player() -> Node2D:
	# Корень сцены игрока — CharacterBody2D с ActorMovement (группа Player).
	for node in get_tree().get_nodes_in_group("Player"):
		if node is CharacterBody2D and not node.is_queued_for_deletion():
			return node
	return null


## Компоненты сцены игрока: у корня (CharacterBody2D + ActorMovement)
## больше нет .health/.equipment — берём узлы по именам.
func _player_health(player: Node2D) -> ActorHealth:
	return player.get_node("ActorHealth") as ActorHealth


func _player_equipment(player: Node2D) -> ActorEquipment:
	return player.get_node("ActorEquipment") as ActorEquipment


func _passive() -> PassiveAbility:
	var player := _find_player()
	return player.get_node_or_null("PassiveAbility") as PassiveAbility if player else null


func _available() -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	if reward_profile == null:
		return result
	var has_passive := _passive() != null
	for entry in _entries:
		if not reward_profile.allows(entry):
			continue
		if entry.category == TerminalLootEntry.Category.ACTIVE:
			continue
		if entry.category == TerminalLootEntry.Category.PASSIVE and not has_passive:
			continue
		result.append(entry)
	return result


func can_retry() -> bool:
	return not _consumed and not _granting and not _available().is_empty()


func roll_offer() -> TerminalLootEntry:
	if _consumed or _granting:
		return null
	_selected = reward_profile.choose(_available()) if reward_profile != null else null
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
	if entry.category == TerminalLootEntry.Category.PASSIVE:
		var passive := _passive()
		var passive_id: String = entry.reward_id
		if passive == null or passive.current_passive_id == passive_id:
			return false
		return passive.apply_passive(passive_id)
	var player := _find_player()
	var world := get_tree().current_scene
	if not player or _player_health(player).is_dead() or not world or _player_equipment(player).max_weapons < 1:
		return false
	var node := entry.scene.instantiate()
	var weapon := node as Weapon
	if weapon == null:
		node.free()
		return false
	world.add_child(weapon)
	_player_equipment(player).pickup_weapon(weapon)
	if not _player_equipment(player).get_weapons().has(weapon):
		weapon.queue_free()
		return false
	return true
