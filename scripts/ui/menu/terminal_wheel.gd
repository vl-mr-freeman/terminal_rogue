class_name TerminalWheel extends Control

signal spin_started

signal spin_finished(entry: TerminalLootEntry)

@export_group("Wheel")
@export var slot_size: Vector2 = Vector2(42, 42)
@export_range(0, 32, 1) var slot_gap: int = 4
@export_range(1, 11, 2) var visible_slots: int = 5
@export_range(10, 200, 1) var strip_length: int = 40
@export_range(0.5, 10.0, 0.1) var spin_duration: float = 3.5
@export_range(1, 100, 1) var min_spin_steps: int = 15
@export_range(1, 100, 1) var max_spin_steps: int = 25
@export var slot_frame_texture: Texture2D
@export_group("Audio")
@export var spin_sound: AudioStream
@export var tick_sound: AudioStream
const ICON_INSET := 4.0

var _window: Control
var _strip: Control
var _slots: Array[Control] = []
var _entries: Array[TerminalLootEntry] = []
var _center_index := 0
var _spinning := false
var _spin_elapsed := 0.0
var _spin_from_x := 0.0
var _spin_to_x := 0.0
var _spin_target := 0
var _last_passed_cell := -1


func _ready() -> void:
	_window = Control.new()
	_window.name = "Window"
	_window.clip_contents = true
	_window.use_parent_material = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_window)
	_strip = Control.new()
	_strip.name = "Strip"
	_strip.use_parent_material = true
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(_strip)
	_layout_window()


func setup(entries: Array[TerminalLootEntry]) -> void:
	_entries = entries
	_kill_spin()
	_rebuild_strip()
	_center_index = int(_slots.size() / 2.0)
	_apply_offset_for_center()


func spin(result: TerminalLootEntry) -> void:
	if _spinning:
		return
	if _entries.is_empty():
		push_warning("TerminalWheel: the entries list is empty, nothing to spin")
		return
	_kill_spin()
	_ensure_strip_room()
	var target := _center_index + randi_range(min_spin_steps, max_spin_steps)
	_set_slot_item(_slots[target], result)
	_begin_spin(target)


func is_spinning() -> bool:
	return _spinning


func current_entry() -> TerminalLootEntry:
	if _center_index < 0 or _center_index >= _slots.size():
		return null
	return _slots[_center_index].get_meta(&"entry") as TerminalLootEntry


func stop() -> void:
	_kill_spin()


func _process(_delta: float) -> void:
	if not _spinning:
		return
	_spin_elapsed += RealTime.delta(self)
	var t := clampf(_spin_elapsed / maxf(spin_duration, 0.01), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 4.0)
	_apply_strip_x(lerpf(_spin_from_x, _spin_to_x, eased))
	if t >= 1.0:
		set_process(false)
		_on_spin_finished(_spin_target)


func _begin_spin(target: int) -> void:
	_spinning = true
	_last_passed_cell = _center_index
	spin_started.emit()
	_play(spin_sound)
	_spin_from_x = _strip.position.x
	_spin_to_x = _strip_x_for_center(target)
	_spin_elapsed = 0.0
	_spin_target = target
	set_process(true)


func _on_spin_finished(target: int) -> void:
	_spinning = false
	_center_index = target
	spin_finished.emit(current_entry())


func play_reward(landed: TerminalLootEntry) -> void:
	if landed != null and landed.rarity != null:
		_play(landed.rarity.drop_sound)


func _kill_spin() -> void:
	_spinning = false
	set_process(false)


func _step() -> float:
	return slot_size.x + float(slot_gap)


func _layout_window() -> void:
	var window_size := Vector2(
		float(visible_slots) * slot_size.x + float(visible_slots - 1) * float(slot_gap), slot_size.y
	)
	_window.size = window_size
	_window.position = (size - window_size) / 2.0


func _rebuild_strip() -> void:
	for child in _strip.get_children():
		_strip.remove_child(child)
		child.queue_free()
	_slots.clear()
	for i in range(strip_length):
		var slot := _create_slot()
		_strip.add_child(slot)
		slot.position = Vector2(float(i) * _step(), 0.0)
		_slots.append(slot)
		_set_slot_item(slot, _roll_weighted_entry())


func _strip_x_for_center(index: int) -> float:
	return _window.size.x / 2.0 - float(index) * _step() - slot_size.x / 2.0


func _apply_offset_for_center() -> void:
	_strip.position.x = _strip_x_for_center(_center_index)


func _ensure_strip_room() -> void:
	if _center_index + max_spin_steps < _slots.size() - 1:
		return
	_center_index = mini(int(_slots.size() / 4.0), 8)
	var need := _center_index + max_spin_steps + 2
	if need > _slots.size():
		_extend_strip(need - _slots.size())
	_apply_offset_for_center()


func _extend_strip(count: int) -> void:
	for _i in range(count):
		var slot := _create_slot()
		slot.position = Vector2(float(_slots.size()) * _step(), 0.0)
		_strip.add_child(slot)
		_slots.append(slot)
		_set_slot_item(slot, _roll_weighted_entry())


func _create_slot() -> TextureRect:
	var slot := TextureRect.new()
	slot.custom_minimum_size = slot_size
	slot.size = slot_size
	slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slot.stretch_mode = TextureRect.STRETCH_SCALE
	slot.texture = slot_frame_texture
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	slot.set_meta(&"icon", icon)
	slot.set_meta(&"backdrop", backdrop)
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


func _apply_strip_x(value: float) -> void:
	_strip.position.x = value
	var cell := int(floor((_window.size.x / 2.0 - value) / _step()))
	if cell != _last_passed_cell:
		_last_passed_cell = cell
		_play(tick_sound)


func _roll_weighted_entry() -> TerminalLootEntry:
	if _entries.is_empty():
		return null
	return _entries.pick_random() as TerminalLootEntry


func _play(stream: AudioStream) -> void:
	if stream != null:
		Sfx.play_stream(stream)
