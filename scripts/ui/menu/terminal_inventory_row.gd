class_name TerminalInventoryRow extends Control

signal selection_changed(entry: TerminalLootEntry)

const WEAPON_SLOTS := 2
const MIN_PASSIVE_SLOTS := 2
const ACTIVE_SLOTS := 1
const ROW_PADDING := 12.0

@export_group("Row")
@export var slot_size: Vector2 = Vector2(42, 42)
@export_range(0, 32, 1) var slot_gap: int = 4
@export var slot_frame_texture: Texture2D
@export var selected_frame_texture: Texture2D
const ICON_INSET := 4.0
const FRAME_OVERHANG := 2.0

var _items: Array[TerminalLootEntry] = []
var _categories: Array[TerminalLootEntry.Category] = []
var _slots: Array[Control] = []
var _selected_index := -1
var _base_width := 236.0
var locked := false
var _punch: FramePunch


func _ready() -> void:
        clip_contents = true
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        _base_width = size.x
        _punch = FramePunch.new()
        add_child(_punch)


func setup_slots(
        weapons: Array[TerminalLootEntry],
        passives: Array[TerminalLootEntry],
        actives: Array[TerminalLootEntry]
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
        _select_index(0, true)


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
                _punch.punch(slot.get_meta(&"frame") as TextureRect)


func fill_selected(entry: TerminalLootEntry) -> void:
        if entry == null or _selected_index < 0 or _selected_index >= _items.size():
                return
        _items[_selected_index] = entry
        _set_slot_item(_slots[_selected_index], entry)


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


func _select_index(index: int, silent: bool) -> void:
        if locked or index < 0 or index >= _slots.size():
                return
        var changed := index != _selected_index
        _selected_index = index
        for i in range(_slots.size()):
                (_slots[i].get_meta(&"frame") as TextureRect).visible = i == index
        if not silent and changed:
                _punch.punch(_slots[index].get_meta(&"frame") as TextureRect)
                var entry := _items[index]
                if entry != null and entry.rarity != null:
                        Sfx.play_stream(entry.rarity.drop_sound)
        selection_changed.emit(_items[index])


func _rebuild(items: Array[TerminalLootEntry], categories: Array[TerminalLootEntry.Category]) -> void:
        for child in get_children():
                if child is FramePunch:
                        continue
                remove_child(child)
                child.queue_free()
        _slots.clear()
        _items = items.duplicate()
        _categories = categories.duplicate()
        var count := _items.size()
        if count == 0:
                return
        var total_width := float(count) * slot_size.x + float(count - 1) * float(slot_gap)
        var width := _fit_width(total_width + ROW_PADDING)
        var start_x := (width - total_width) / 2.0
        var start_y := (size.y - slot_size.y) / 2.0
        for i in range(count):
                var slot := _create_slot()
                add_child(slot)
                slot.position = Vector2(start_x + float(i) * (slot_size.x + float(slot_gap)), start_y)
                _slots.append(slot)
                _set_slot_item(slot, _items[i])
                slot.gui_input.connect(_on_slot_gui_input.bind(i))


func _fit_width(min_width: float) -> float:
        var width := maxf(_base_width, min_width)
        offset_left = -(width * 0.5)
        offset_right = width * 0.5
        size = Vector2(width, size.y)
        return width


func _create_slot() -> TextureRect:
        var slot := TextureRect.new()
        slot.custom_minimum_size = slot_size
        slot.size = slot_size
        slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        slot.stretch_mode = TextureRect.STRETCH_SCALE
        slot.texture = slot_frame_texture
        slot.pivot_offset = slot_size / 2.0
        slot.mouse_filter = Control.MOUSE_FILTER_STOP
        slot.use_parent_material = true
        var backdrop := TextureRect.new()
        backdrop.name = "RarityBackdrop"
        backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
        backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        backdrop.stretch_mode = TextureRect.STRETCH_SCALE
        backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(backdrop)
        var icon := TextureRect.new()
        icon.name = "Icon"
        icon.set_anchors_preset(Control.PRESET_FULL_RECT)
        icon.offset_left = ICON_INSET
        icon.offset_top = ICON_INSET
        icon.offset_right = -ICON_INSET
        icon.offset_bottom = -ICON_INSET
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(icon)
        var frame_size := slot_size + Vector2(FRAME_OVERHANG, FRAME_OVERHANG) * 2.0
        var selected_frame := TextureRect.new()
        selected_frame.name = "SelectedFrame"
        selected_frame.texture = selected_frame_texture
        selected_frame.position = -Vector2(FRAME_OVERHANG, FRAME_OVERHANG)
        selected_frame.size = frame_size
        selected_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        selected_frame.stretch_mode = TextureRect.STRETCH_SCALE
        selected_frame.pivot_offset = frame_size / 2.0
        selected_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
        selected_frame.visible = false
        slot.add_child(selected_frame)
        slot.set_meta(&"icon", icon)
        slot.set_meta(&"backdrop", backdrop)
        slot.set_meta(&"frame", selected_frame)
        return slot


func _set_slot_item(slot: Control, entry: TerminalLootEntry) -> void:
        slot.set_meta(&"entry", entry)
        (slot.get_meta(&"icon") as TextureRect).texture = entry.icon if entry != null else null
        var backdrop := slot.get_meta(&"backdrop") as TextureRect
        var tier := entry.rarity if entry != null else null
        if tier == null or tier.backdrop == null:
                backdrop.texture = null
                return
        backdrop.texture = tier.backdrop
        backdrop.modulate = tier.color


func _slot_at(index: int) -> Control:
        if index < 0 or index >= _slots.size():
                return null
        return _slots[index]
