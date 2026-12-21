class_name TerminalMenu extends MenuScreen
@onready var wheel: TerminalWheel = $"CanvasLayer/Wheel"
@onready var inventory_row: TerminalInventoryRow = $"CanvasLayer/InventoryRow"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

const Category = TerminalLootEntry.Category
const Result = TerminalLootEntry.Result
var _terminal: Terminal
var _recipient: PlayerLootApplier
var _offer: TerminalLootEntry
var _punch: FramePunch


func _ready() -> void:
	super._ready()
	_punch = FramePunch.new()
	add_child(_punch)
	wheel.spin_finished.connect(_on_wheel_spin_finished)
	inventory_row.selection_changed.connect(_on_inventory_selection_changed)
	GameEvents.terminal_requested.connect(_on_terminal_requested)


func _on_terminal_requested(terminal: Terminal) -> void:
	if not is_instance_valid(terminal):
		return
	if _terminal or _offer:
		_clear_selection()
	_recipient = _player_applier()
	if not _recipient:
		return
	_terminal = terminal
	_terminal.tree_exiting.connect(_cancel_session)
	_recipient.tree_exiting.connect(_cancel_session)
	_sync_row(0)
	MenuEvents.emit_menu_requested(MenuEvents.Type.TERMINAL, false)


func _sync_row(index: int, notify := true) -> void:
	inventory_row.setup_slots(_items(Category.WEAPON, 2), _items(Category.PASSIVE, 2),
			_items(Category.ACTIVE, 1), index, notify)


func _items(category: TerminalLootEntry.Category, count: int) -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	result.resize(count)
	for i in count:
		for entry in _terminal.loot_table:
			if entry and _recipient.matches(category, i, entry):
				result[i] = entry
				break
	return result


func set_target(value: bool) -> void:
	if not value and (_terminal or _offer):
		_clear_selection()
	super.set_target(value)


func _cancel_session() -> void:
	_clear_selection()
	if is_inside_tree():
		MenuEvents.emit_menu_requested(MenuEvents.Type.INGAME, false)


func _clear_selection() -> void:
	wheel.stop()
	if is_instance_valid(_terminal):
		_terminal.cancel_offer()
		_terminal.tree_exiting.disconnect(_cancel_session)
	if is_instance_valid(_recipient):
		_recipient.tree_exiting.disconnect(_cancel_session)
	_recipient = null
	_terminal = null
	_offer = null
	inventory_row.clear()
	_punch.clear()
	selected_frame.scale = Vector2.ONE


func _on_touch_screen_button_play_pressed() -> void:
	if not is_instance_valid(_terminal) or inventory_row.locked or wheel.is_spinning() or inventory_row.selected_index < 0:
		return
	if not is_instance_valid(_recipient) or _player_applier() != _recipient or _terminal.is_queued_for_deletion():
		_cancel_session()
		return
	if _terminal.spins_left <= 0:
		_show_ad_placeholder()
		return
	_offer = _terminal.roll_offer(inventory_row.current_category(), inventory_row.current_entry(),
			inventory_row.local_index(), _recipient)
	if not _offer:
		_sync_row(inventory_row.selected_index)
		return
	inventory_row.locked = true
	wheel.spin(_offer)
	if not wheel.is_spinning() or not _terminal.start_spin(_offer):
		wheel.stop()
		_terminal.cancel_offer()
		_offer = null
		inventory_row.locked = false


func _player_applier() -> PlayerLootApplier:
	for node in get_tree().get_nodes_in_group("Player"):
		if node is CharacterBody2D and not node.is_queued_for_deletion():
			return node.get_node_or_null("PlayerLootApplier") as PlayerLootApplier
	return null


func _on_touch_screen_button_cancel_pressed() -> void:
	_cancel_session()


func _on_inventory_selection_changed(_entry: TerminalLootEntry) -> void:
	if is_instance_valid(_terminal) and not inventory_row.locked:
		wheel.setup(_terminal.entries_for_category(inventory_row.current_category()))


func _on_wheel_spin_finished(landed: TerminalLootEntry) -> void:
	if not inventory_row.locked or not _offer or wheel.is_spinning():
		return
	if not is_instance_valid(_terminal) or not is_instance_valid(_recipient) or _player_applier() != _recipient:
		_cancel_session()
		return
	var offer := _offer
	_offer = null
	var index := inventory_row.selected_index
	var result := Result.INVALID
	if landed == offer:
		result = _terminal.claim_offer(offer, inventory_row.current_entry(), inventory_row.local_index())
	else:
		_terminal.cancel_offer()
	if not is_instance_valid(_terminal):
		return
	_sync_row(index, result == Result.INVALID)
	if result == Result.GRANTED:
		wheel.play_reward(offer)
		punch_frame(selected_frame)
		inventory_row.punch_selection()


func punch_frame(frame: TextureRect) -> void:
	_punch.punch(frame)


func _show_ad_placeholder() -> void:
	push_warning("TerminalMenu: no free spins left, ad placeholder")
	punch_frame(selected_frame)
