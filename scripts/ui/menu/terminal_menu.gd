class_name TerminalMenu extends MenuScreen

@export_group("Wheel")
@export var spin_duration: float = 3.5
@export_range(40, 100, 1) var total_strip_items: int = 50
@export_range(0.0, 1.0, 0.01) var weapon_chance: float = 0.7

@export_group("Items")
@export var slot_frame_texture: Texture2D

@onready var scroll_container: ScrollContainer = $"CanvasLayer/ScrollContainer"
@onready var items_row: HBoxContainer = $"CanvasLayer/ScrollContainer/HBoxContainer"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"
@onready var select_button: TouchScreenButton = $"CanvasLayer/HBoxContainer/TouchScreenButton (Select)"
@onready var retry_button: TouchScreenButton = $"CanvasLayer/HBoxContainer/TouchScreenButton (Retry)"

var _catalog: Array[Dictionary] = []
var _session_terminal: Terminal
var _granting := false
var _is_spinning := false
var _is_ready_wheel := false
var _current_index := 0
var _pending_win_index := -1
var _selected_item: Dictionary = {}
var _strip_items: Array[TextureRect] = []
var _tween: Tween


func _ready() -> void:
	_catalog = RewardCatalog.build_items()
	await _setup_wheel()


func open_for_terminal(terminal: Terminal) -> void:
	if not _is_ready_wheel or _is_spinning or _granting or terminal == null or terminal.is_reward_claimed():
		return
	if terminal == _session_terminal and not _selected_item.is_empty():
		MenuEvents.menu_requested.emit(MenuEvents.Type.TERMINAL)
		return
	_session_terminal = terminal
	var first_item := _roll_available_item()
	if first_item.is_empty():
		return
	_selected_item = first_item
	_session_terminal.record_offer(str(first_item["id"]))
	_set_slot_item(_strip_items[_current_index], first_item)
	scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)
	MenuEvents.menu_requested.emit(MenuEvents.Type.TERMINAL)
	_update_buttons()


func _setup_wheel() -> void:
	var prototypes: Array[TextureRect] = []
	for child in items_row.get_children():
		if child is TextureRect:
			prototypes.append(child)
	if prototypes.is_empty():
		push_error("В HBoxContainer нет TextureRect для слота рулетки")
		return

	var slot_size := selected_frame.size
	if slot_size.x <= 0.0 or slot_size.y <= 0.0:
		slot_size = prototypes[0].size
	if slot_frame_texture == null:
		slot_frame_texture = prototypes[0].texture

	for child in items_row.get_children():
		items_row.remove_child(child)
		child.queue_free()

	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll_container.clip_contents = true
	scroll_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spacer_width := maxf(0.0, scroll_container.size.x / 2.0 - slot_size.x / 2.0)
	_add_spacer("LeftSpacer", spacer_width, slot_size.y)

	_strip_items.clear()
	for _i in range(total_strip_items):
		var slot := _create_slot(slot_size)
		items_row.add_child(slot)
		_strip_items.append(slot)
		_set_slot_item(slot, _catalog.pick_random())

	_add_spacer("RightSpacer", spacer_width, slot_size.y)
	items_row.queue_sort()
	await get_tree().process_frame
	await get_tree().process_frame
	_current_index = int(total_strip_items / 2.0)
	scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)
	await get_tree().process_frame
	scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)
	_is_ready_wheel = true
	_update_buttons()


func _add_spacer(spacer_name: String, width: float, height: float) -> void:
	var spacer := Control.new()
	spacer.name = spacer_name
	spacer.custom_minimum_size = Vector2(width, height)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items_row.add_child(spacer)


func _create_slot(slot_size: Vector2) -> TextureRect:
	var slot := TextureRect.new()
	slot.custom_minimum_size = slot_size
	slot.size = slot_size
	slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slot.stretch_mode = TextureRect.STRETCH_SCALE
	slot.texture = slot_frame_texture
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 4
	icon.offset_top = 4
	icon.offset_right = -4
	icon.offset_bottom = -4
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	return slot


func _set_slot_item(slot: TextureRect, item_data: Dictionary) -> void:
	slot.set_meta("item_data", item_data)
	var icon := slot.get_node_or_null("Icon") as TextureRect
	if icon:
		icon.texture = item_data.get("texture") as Texture2D


func _available_items(kind: String = "") -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	if _session_terminal == null:
		return available
	for item in _catalog:
		if kind != "" and str(item["kind"]) != kind:
			continue
		if _session_terminal.has_offered(str(item["id"])):
			continue
		if item["kind"] == "passive":
			var player := get_tree().get_first_node_in_group("Player")
			var passive = player.get_node_or_null("PassiveAbility") if player else null
			if passive and passive.current_passive_id == str(item["passive_id"]):
				continue
		available.append(item)
	return available


func _roll_available_item() -> Dictionary:
	var weapons := _available_items("weapon")
	var passives := _available_items("passive")
	if weapons.is_empty():
		return passives.pick_random() if not passives.is_empty() else {}
	if passives.is_empty():
		return weapons.pick_random()
	return weapons.pick_random() if randf() < weapon_chance else passives.pick_random()


func _on_touch_screen_button_retry_pressed() -> void:
	if not _is_ready_wheel or _is_spinning or _granting or not is_instance_valid(_session_terminal):
		return
	var next_item := _roll_available_item()
	if next_item.is_empty():
		_update_buttons()
		return
	_session_terminal.record_offer(str(next_item["id"]))
	_is_spinning = true
	_update_buttons()
	_spin_wheel(next_item)


func _on_touch_screen_button_select_pressed() -> void:
	if _is_spinning or _granting or not _is_ready_wheel or _selected_item.is_empty() or not is_instance_valid(_session_terminal):
		return
	if _session_terminal.is_reward_claimed():
		return
	_granting = true
	if not _grant_selected_item():
		_granting = false
		push_error("Не удалось выдать награду %s; выбор оставлен." % _selected_item.get("id", "unknown"))
		return
	_session_terminal.claim_reward()
	MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME)
	_session_terminal = null
	_selected_item = {}
	_granting = false
	_update_buttons()


func _grant_selected_item() -> bool:
	var player := get_tree().get_first_node_in_group("Player")
	if player == null:
		return false
	if _selected_item.get("kind") == "weapon":
		var scene := load(str(_selected_item.get("scene", ""))) as PackedScene
		var equipment := player.get_node_or_null("ActorEquipment") as ActorEquipment
		if scene == null or equipment == null or equipment.max_weapons < 1 or not get_tree().current_scene:
			return false
		var weapon := scene.instantiate() as Weapon
		if weapon == null:
			return false
		get_tree().current_scene.add_child(weapon)
		equipment.pickup_weapon(weapon)
		if not equipment.get_weapons().has(weapon):
			weapon.queue_free()
			return false
		return true
	if _selected_item.get("kind") == "passive":
		var passive = player.get_node_or_null("PassiveAbility")
		return passive != null and passive.apply_passive(str(_selected_item.get("passive_id", "")))
	return false


func _spin_wheel(win_item: Dictionary) -> void:
	if _tween and _tween.is_running():
		_tween.kill()
	var min_target := _current_index + 15
	var max_target := _current_index + 25
	if max_target >= _strip_items.size() - 2:
		_current_index = 10
		_set_slot_item(_strip_items[_current_index], _selected_item)
		scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)
		min_target = _current_index + 15
		max_target = _current_index + 25

	_pending_win_index = randi_range(min_target, max_target)
	_set_slot_item(_strip_items[_pending_win_index], win_item)
	var start_scroll := float(scroll_container.scroll_horizontal)
	var target_scroll := float(_get_scroll_for_index(_pending_win_index))
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUART)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_scroll_value, start_scroll, target_scroll, spin_duration)
	_tween.finished.connect(_on_spin_finished)


func _on_spin_finished() -> void:
	_is_spinning = false
	_current_index = _pending_win_index
	_selected_item = _strip_items[_current_index].get_meta("item_data", {})
	if selected_frame:
		var punch := create_tween()
		selected_frame.pivot_offset = selected_frame.size / 2.0
		punch.tween_property(selected_frame, "scale", Vector2(1.12, 1.12), 0.08)
		punch.tween_property(selected_frame, "scale", Vector2.ONE, 0.12)
	_update_buttons()


func _update_buttons() -> void:
	var enabled := not _is_spinning and is_instance_valid(_session_terminal) and not _selected_item.is_empty()
	_set_button_enabled(select_button, enabled)
	_set_button_enabled(retry_button, enabled and not _available_items().is_empty())


func _set_button_enabled(button: TouchScreenButton, enabled: bool) -> void:
	button.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED


func _set_scroll_value(value: float) -> void:
	scroll_container.scroll_horizontal = int(round(value))


func _get_scroll_for_index(index: int) -> int:
	if index < 0 or index >= _strip_items.size():
		return 0
	var item: TextureRect = _strip_items[index]
	return int(round(item.position.x + item.size.x / 2.0 - scroll_container.size.x / 2.0))
