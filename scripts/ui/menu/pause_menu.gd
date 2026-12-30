class_name PauseMenu extends MenuScreen

@onready var _pause_buttons: HBoxContainer = $HBoxContainer

var _debug := CenterContainer.new()
var _choices := HBoxContainer.new()
var _choosing_for: CharacterBody2D
var _feedback := Label.new()


func _ready() -> void:
	_build_debug_menu()
	super._ready()


func _build_debug_menu() -> void:
	_debug.name = "DebugItems"
	# Панель собрана кодом, поэтому наследование материала экрана включается
	# здесь же — это её единственное отличие от сцен, собранных в редакторе.
	_debug.use_parent_material = true
	add_child(_debug)
	_debug.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_debug.hide()
	var rows := VBoxContainer.new()
	rows.use_parent_material = true
	_debug.add_child(rows)
	var weapons := _section(rows, "WEAPONS", 6)
	var passives := _section(rows, "PASSIVES", 7)
	var actions := _section(rows, "ACTIVE", 6)
	var grids := {
		TerminalLootEntry.Category.WEAPON: weapons,
		TerminalLootEntry.Category.PASSIVE: passives,
		TerminalLootEntry.Category.ACTIVE: actions,
	}
	var catalog := preload("res://scenes/interactive/terminal.tscn").instantiate() as Terminal
	for item in catalog.loot_table:
		if not item or not grids.has(item.category):
			continue
		var grid: GridContainer = grids[item.category]
		var button := _button(item.icon, _grant.bind(item))
		button.tooltip_text = item.reward_id
		grid.add_child(button)
	catalog.free()

	_choices.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_choices.use_parent_material = true
	rows.add_child(_choices)
	_choices.hide()
	_feedback.use_parent_material = true
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_feedback)
	var back := _button(preload("res://assets/sprites/ui/texture/button/icon_cross.tres"), _close_debug)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(back)


func _section(rows: VBoxContainer, title: String, columns: int) -> GridContainer:
	var label := Label.new()
	label.use_parent_material = true
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(label)
	var grid := GridContainer.new()
	grid.use_parent_material = true
	grid.columns = columns
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rows.add_child(grid)
	return grid


func _button(icon: Texture2D, action: Callable) -> Button:
	var button := Button.new()
	button.use_parent_material = true
	button.custom_minimum_size = Vector2(42, 42)
	button.expand_icon = true
	button.icon = icon
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(action)
	return button


func _open_debug() -> void:
	if not get_tree().paused or not _pause_buttons.is_visible_in_tree():
		return
	_pause_buttons.hide()
	$"Button (Debug)".hide()
	_feedback.text = "DEBUG"
	_debug.show()


func _close_debug() -> void:
	_cancel_choice()
	_debug.hide()
	$"Button (Debug)".show()
	_pause_buttons.show()


func _on_show_started() -> void:
	_close_debug()


func _debug_player() -> CharacterBody2D:
	if get_tree().paused and _debug.is_visible_in_tree() and _debug.can_process():
		for node in get_tree().get_nodes_in_group("Player"):
			if node is CharacterBody2D and not node.is_queued_for_deletion():
				return node
	return null


func _grant(item: TerminalLootEntry) -> void:
	var player := _debug_player()
	if not player:
		return
	var applier := player.get_node("PlayerLootApplier") as PlayerLootApplier
	_cancel_choice()
	if item.category == TerminalLootEntry.Category.PASSIVE:
		if applier.owns(item):
			return
		var slot := player.get_node("PassiveSlot") as PassiveSlot
		if slot.effects().size() == PassiveSlot.LIMIT:
			_choosing_for = player
			player.tree_exiting.connect(_cancel_choice)
			for i in PassiveSlot.LIMIT:
				var action := _replace_passive.bind(item, player, i, slot.effect_id(i))
				_choices.add_child(_button(slot.effect_at(i).display_icon(), action))
			_choices.add_child(_button(preload("res://assets/sprites/ui/texture/button/icon_cross.tres"), _cancel_choice))
			_feedback.text = "REPLACE PASSIVE / CANCEL"
			_choices.show()
			return
	_apply_debug(applier, item)


func _replace_passive(item: TerminalLootEntry, player: CharacterBody2D, index: int, expected: int) -> void:
	var valid := is_instance_valid(player) and player == _choosing_for and player == _debug_player()
	_cancel_choice()
	if valid:
		_apply_debug(player.get_node("PlayerLootApplier"), item, index, expected)


func _cancel_choice() -> void:
	if is_instance_valid(_choosing_for):
		_choosing_for.tree_exiting.disconnect(_cancel_choice)
	_choosing_for = null
	_choices.hide()
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	_feedback.text = "DEBUG"


func set_target(value: bool) -> void:
	if not value:
		_cancel_choice()
	super.set_target(value)


func _apply_debug(applier: PlayerLootApplier, item: TerminalLootEntry, index := -1, expected := -1) -> void:
	if applier.grant_debug(item, index, expected):
		RunSync.begin_debug_session()
		_feedback.text = item.reward_id


func _on_button_debug_pressed() -> void:
	_open_debug()


func _on_button_quit_pressed() -> void:
	GameEvents.emit_quit_requested()


func _on_button_settings_pressed() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.SETTINGS)


func _on_button_resume_pressed() -> void:
	MenuEvents.emit_menu_back_requested()
