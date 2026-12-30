class_name TerminalInventoryRow extends Control

signal selection_changed(entry: TerminalLootEntry)

const WEAPON_SLOTS := 2
const MIN_PASSIVE_SLOTS := 2
const ACTIVE_SLOTS := 1

@onready var _template: TextureRect = $"Slot (Template)"

var _items: Array[TerminalLootEntry] = []
var _categories: Array[TerminalLootEntry.Category] = []
var _slots: Array[Control] = []
var selected_index: int:
	get: return _selected_index
var _selected_index := -1
var locked := false
var _punch: FramePunch


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_punch = FramePunch.new()
	add_child(_punch)


func setup_slots(
	weapons: Array[TerminalLootEntry],
	passives: Array[TerminalLootEntry],
	actives: Array[TerminalLootEntry],
	selection := 0,
	notify := true
) -> void:
	locked = false
	_selected_index = -1
	_punch.clear()
	var items: Array[TerminalLootEntry] = []
	var categories: Array[TerminalLootEntry.Category] = []
	_fill_category(items, categories, TerminalLootEntry.Category.WEAPON, weapons, WEAPON_SLOTS)
	_fill_category(
		items,
		categories,
		TerminalLootEntry.Category.PASSIVE,
		passives,
		MIN_PASSIVE_SLOTS
	)
	_fill_category(items, categories, TerminalLootEntry.Category.ACTIVE, actives, ACTIVE_SLOTS)
	_rebuild(items, categories)
	_select_index(selection, true, notify)


func _fill_category(
	items: Array[TerminalLootEntry],
	categories: Array[TerminalLootEntry.Category],
	category: TerminalLootEntry.Category,
	entries: Array[TerminalLootEntry],
	count: int
) -> void:
	for i in count:
		items.append(entries[i] if i < entries.size() else null)
		categories.append(category)


func current_entry() -> TerminalLootEntry:
	if _selected_index < 0 or _selected_index >= _items.size():
		return null
	return _items[_selected_index]


func current_category() -> TerminalLootEntry.Category:
	if _selected_index >= 0 and _selected_index < _categories.size():
		return _categories[_selected_index]
	var entry := current_entry()
	return entry.category if entry != null else TerminalLootEntry.Category.WEAPON


func punch_selection() -> void:
	var slot := _slot_at(_selected_index)
	if slot != null:
		_punch.punch(slot.get_node("SelectedFrame") as TextureRect)


func local_index() -> int:
	return _selected_index - _categories.find(current_category())


func clear() -> void:
	locked = false
	_selected_index = -1
	_punch.clear()
	_rebuild([], [])


func _on_slot_gui_input(event: InputEvent, index: int) -> void:
	if locked:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			_select_index(index, false)
			accept_event()


func _select_index(index: int, silent: bool, notify := true) -> void:
	if locked or index < 0 or index >= _slots.size():
		return
	var changed := index != _selected_index
	_selected_index = index
	for i in range(_slots.size()):
		(_slots[i].get_node("SelectedFrame") as TextureRect).visible = i == index
	if not silent and changed:
		_punch.punch(_slots[index].get_node("SelectedFrame") as TextureRect)
		var entry := _items[index]
		if entry != null and entry.rarity != null:
			Sfx.play_stream(entry.rarity.drop_sound)
	if notify:
		selection_changed.emit(_items[index])


func _rebuild(items: Array[TerminalLootEntry], categories: Array[TerminalLootEntry.Category]) -> void:
	for child in get_children():
		if child == _punch or child == _template:
			continue
		remove_child(child)
		child.queue_free()
	_slots.clear()
	_items = items.duplicate()
	_categories = categories.duplicate()
	var count := _items.size()
	if count == 0:
		return
	# Ширина ряда и вертикальное центрирование - из собственных размеров узла.
	var slot_width := _template.custom_minimum_size.x
	var gap := float(get_theme_constant(&"separation", &"HBoxContainer"))
	var total_width := float(count) * slot_width + float(count - 1) * gap
	var start_x := (size.x - total_width) / 2.0
	var start_y := (size.y - _template.custom_minimum_size.y) / 2.0
	for i in range(count):
		var slot := _create_slot()
		add_child(slot)
		slot.position = Vector2(start_x + float(i) * (slot_width + gap), start_y)
		_slots.append(slot)
		_set_slot_item(slot, _items[i])
		slot.gui_input.connect(_on_slot_gui_input.bind(i))


func _create_slot() -> TextureRect:
	# Слот - копия шаблона из сцены: рамка, инсет иконки и подсветка
	# выбора настраиваются в редакторе, код не задаёт ни текстур, ни размеров.
	var slot := _template.duplicate() as TextureRect
	slot.visible = true
	return slot


func _set_slot_item(slot: Control, entry: TerminalLootEntry) -> void:
	slot.set_meta(&"entry", entry)
	(slot.get_node("Icon") as TextureRect).texture = entry.icon if entry != null else null
	var backdrop := slot.get_node("RarityBackdrop") as TextureRect
	var tier := entry.rarity if entry != null else null
	if tier == null or tier.backdrop == null:
		backdrop.texture = null
		return
	backdrop.texture = tier.backdrop


func _slot_at(index: int) -> Control:
	if index < 0 or index >= _slots.size():
		return null
	return _slots[index]
