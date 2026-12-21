class_name TerminalMenu extends MenuScreen
@onready var wheel: TerminalWheel = $"CanvasLayer/Wheel"
@onready var inventory_row: TerminalInventoryRow = $"CanvasLayer/InventoryRow"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

var _weapon_indices: Array[int] = []
var _terminal: Terminal
var _offer: TerminalLootEntry
var _punch: FramePunch
var _owned_weapon_paths := PackedStringArray()
var _equipped_passive_path := ""
var _ability_id := ""
var _has_ability := false

func _ready() -> void:
		super._ready()
		_punch = FramePunch.new()
		add_child(_punch)
		wheel.spin_finished.connect(_on_wheel_spin_finished)
		inventory_row.selection_changed.connect(_on_inventory_selection_changed)
		GameEvents.terminal_requested.connect(_on_terminal_requested)
		PlayerEvents.ability_changed.connect(_on_ability_changed)
		PlayerEvents.inventory_reported.connect(_on_inventory_reported)

func _on_terminal_requested(terminal: Terminal) -> void:
		if is_instance_valid(_terminal) or wheel.is_spinning() or terminal == null:
				return
		_terminal = terminal
		wheel.stop()
		inventory_row.setup_items(_owned_entries())
		MenuEvents.emit_menu_requested(MenuEvents.Type.TERMINAL, false)

func _on_ability_changed(reward_id: String, _icon: Texture2D) -> void:
		_ability_id = reward_id

func _on_inventory_reported(weapon_paths: PackedStringArray, passive_scene_path: String, has_ability: bool) -> void:
		_owned_weapon_paths = weapon_paths
		_equipped_passive_path = passive_scene_path
		_has_ability = has_ability

func punch_frame(frame: TextureRect) -> void:
		_punch.punch(frame)

func set_target(value: bool) -> void:
		if not value and _terminal != null:
				wheel.stop()
				if is_instance_valid(_terminal):
						_terminal.cancel_offer()
				_clear_selection()
		super.set_target(value)


func _clear_selection() -> void:
		inventory_row.clear()
		_terminal = null
		_offer = null
		_punch.clear()
		selected_frame.scale = Vector2.ONE

func _on_touch_screen_button_play_pressed() -> void:
		if not is_instance_valid(_terminal) or inventory_row.locked or inventory_row.selected_index < 0:
				return
		var recipient := _player_applier()
		if not recipient:
				return
		var bet := inventory_row.current_entry()
		var category := bet.category if bet else TerminalLootEntry.Category.PASSIVE
		_offer = _terminal.roll_offer(category, bet, _weapon_indices[inventory_row.selected_index], recipient)
		if not _offer:
				return
		inventory_row.locked = true
		wheel.spin(_offer)
		if not wheel.is_spinning():
				_terminal.cancel_offer()
				_offer = null
				inventory_row.locked = false


func _player_applier() -> PlayerLootApplier:
		for node in get_tree().get_nodes_in_group("Player"):
				if node is CharacterBody2D and not node.is_queued_for_deletion():
						return node.get_node_or_null("PlayerLootApplier") as PlayerLootApplier
		return null


func _on_touch_screen_button_cancel_pressed() -> void:
		if inventory_row.locked:
				return
		MenuEvents.emit_menu_requested(MenuEvents.Type.INGAME, false)


func _on_inventory_selection_changed(entry: TerminalLootEntry) -> void:
		if not is_instance_valid(_terminal) or inventory_row.locked:
				return
		var category := entry.category if entry else TerminalLootEntry.Category.PASSIVE
		wheel.setup(_terminal.entries_for_category(category))


func _on_wheel_spin_finished(landed: TerminalLootEntry) -> void:
		if not inventory_row.locked or not _offer or wheel.is_spinning():
				return
		var offer := _offer
		_offer = null
		if not is_instance_valid(_terminal):
				_clear_selection()
				return
		var index := inventory_row.selected_index
		var bet := inventory_row.current_entry()
		var result := TerminalLootEntry.Result.INVALID
		if landed == offer:
				result = _terminal.claim_offer(offer, bet, _weapon_indices[index])
		else:
				_terminal.cancel_offer()
		if result == TerminalLootEntry.Result.REPEAT:
				inventory_row.locked = false
				return
		inventory_row.setup_items(_owned_entries(), index, result == TerminalLootEntry.Result.INVALID)
		if result == TerminalLootEntry.Result.GRANTED:
				wheel.play_reward(offer)
				punch_frame(selected_frame)
				inventory_row.punch_selection()


func _owned_entries() -> Array[TerminalLootEntry]:
		var result: Array[TerminalLootEntry] = []
		_weapon_indices.clear()
		for i in _owned_weapon_paths.size():
				for entry in _terminal.loot_table:
						if entry and entry.scene and entry.scene.resource_path == _owned_weapon_paths[i]:
								result.append(entry)
								_weapon_indices.append(i)
								break
		var passive: TerminalLootEntry
		var ability: TerminalLootEntry
		for entry in _terminal.loot_table:
				if not entry:
						continue
				if entry.passive_scene and entry.passive_scene.resource_path == _equipped_passive_path:
						passive = entry
				if entry.category == TerminalLootEntry.Category.ACTIVE and entry.reward_id == _ability_id:
						ability = entry
		if passive or _equipped_passive_path.is_empty():
				result.append(passive)
				_weapon_indices.append(-1)
		if _has_ability and ability:
				result.append(ability)
				_weapon_indices.append(-1)
		return result
