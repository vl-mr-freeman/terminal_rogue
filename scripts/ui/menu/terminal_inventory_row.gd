class_name TerminalInventoryRow extends Control

signal selection_changed(entry: TerminalLootEntry)

@export_group("Row")
@export var slot_size: Vector2 = Vector2(42, 42)
@export_range(0, 32, 1) var slot_gap: int = 4
@export var slot_frame_texture: Texture2D
@export var selected_frame_texture: Texture2D
const ICON_INSET := 4.0
const FRAME_OVERHANG := 2.0

var _items: Array[TerminalLootEntry] = []
var _slots: Array[Control] = []
var _selected: TerminalLootEntry
var locked := false
var _punch: FramePunch


func _ready() -> void:
        clip_contents = true
        mouse_filter = Control.MOUSE_FILTER_IGNORE
        _punch = FramePunch.new()
        add_child(_punch)


func setup_items(items: Array[TerminalLootEntry]) -> void:
        locked = false
        _selected = null
        _punch.clear()
        _rebuild(items)
        if not _items.is_empty():
                _select(_items[0], true)


func current_entry() -> TerminalLootEntry:
        return _selected


func punch_selection() -> void:
        var slot := _slot_for_entry(_selected)
        if slot != null:
                _punch.punch(slot.get_meta(&"frame") as TextureRect)


func replace_item(old_entry: TerminalLootEntry, new_entry: TerminalLootEntry) -> void:
        if old_entry == null or new_entry == null or old_entry == new_entry:
                return
        for i in range(_items.size()):
                if _items[i] == old_entry:
                        _items[i] = new_entry
        for slot in _slots:
                if slot.get_meta(&"entry") == old_entry:
                        _set_slot_item(slot, new_entry)
        if _selected == old_entry:
                _selected = new_entry


func clear() -> void:
        locked = false
        _selected = null
        _punch.clear()
        _rebuild([])


func _on_slot_gui_input(event: InputEvent, index: int) -> void:
        if locked or _items.is_empty():
                return
        if event is InputEventMouseButton:
                var button := event as InputEventMouseButton
                if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
                        _select(_items[index], false)
                        accept_event()


func _select(entry: TerminalLootEntry, silent: bool) -> void:
        if entry == null or entry == _selected:
                return
        _selected = entry
        for slot in _slots:
                (slot.get_meta(&"frame") as TextureRect).visible = slot.get_meta(&"entry") == entry
        if not silent:
                var frame := _slot_for_entry(entry).get_meta(&"frame") as TextureRect
                _punch.punch(frame)
                if entry.rarity != null:
                        Sfx.play_stream(entry.rarity.drop_sound)
        selection_changed.emit(entry)


func _rebuild(items: Array[TerminalLootEntry]) -> void:
        for child in get_children():
                if child is FramePunch:
                        continue
                remove_child(child)
                child.queue_free()
        _slots.clear()
        _items = items.duplicate()
        if _items.is_empty():
                return
        var count := _items.size()
        var total_width := float(count) * slot_size.x + float(count - 1) * float(slot_gap)
        var start_x := (size.x - total_width) / 2.0
        var start_y := (size.y - slot_size.y) / 2.0
        for i in range(count):
                var slot := _create_slot()
                add_child(slot)
                slot.position = Vector2(start_x + float(i) * (slot_size.x + float(slot_gap)), start_y)
                _slots.append(slot)
                _set_slot_item(slot, _items[i])
                slot.gui_input.connect(_on_slot_gui_input.bind(i))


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


func _slot_for_entry(entry: TerminalLootEntry) -> Control:
        for slot in _slots:
                if slot.get_meta(&"entry") == entry:
                        return slot
        return null
