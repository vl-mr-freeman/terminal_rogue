class_name TerminalInventoryRow extends Control
## Верхний ряд терминала — ВЫБОР СТАВКИ без колеса: все уникальные предметы
## персонажа (оружие, пассивка, активная способность) лежат в ряд кликабельными
## иконками; игрок просто НАЖИМАЕТ на предмет, и над ним появляется рамка
## Selected (с той же пружиной и звуком редкости, что при выпадении приза).
##
## Ряд НЕ прокручивается никогда: пока крутится рулетка, меню блокирует
## клики (set_locked), поэтому «выборочное колесо» больше не существует —
## есть только колесо приза. Ряд строится заново при каждом открытии
## терминала, а после выпадения приза предмет-ставка заменяется им прямо
## в слоте (replace_item), выбор остаётся на этом же слоте.

## Выбор ставки сменился (клик по другому предмету).
signal selection_changed(entry: TerminalLootEntry)

@export_group("Row")
## Размер одной ячейки (совпадает с размером текстуры слота item.png).
@export var slot_size: Vector2 = Vector2(42, 42)
## Зазор между слотами по горизонтали (пиксели).
@export_range(0, 32, 1) var slot_gap: int = 4
## Текстура рамки слота (item.png) — нижний слой слота.
@export var slot_frame_texture: Texture2D
## Текстура рамки выбора (Item_selected.png) — над выбранным слотом.
@export var selected_frame_texture: Texture2D

## Отступ иконки внутри слота (внутрь от рамки) и нахлёст рамки выбора.
const ICON_INSET := 4.0
const FRAME_OVERHANG := 2.0
const PUNCH_DURATION := 0.2
const PUNCH_AMPLITUDE := 0.12

var _items: Array[TerminalLootEntry] = []
var _slots: Array[Control] = []
var _selected: TerminalLootEntry
var _locked := false
## Рамки выбора, «пружинящие» сейчас: TextureRect -> прошедшее время (сек).
var _punch_times: Dictionary = {}


func _ready() -> void:
        # Слишком широкий ряд обрезается окном слота (в норме помещается:
        # максимум 2 ствола + пассивка + активка = 180 px в окне 236 px).
        clip_contents = true
        mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
        if _punch_times.is_empty():
                return
        for frame in _punch_times.keys():
                var elapsed: float = _punch_times[frame] + RealTime.delta(self)
                var t := clampf(elapsed / PUNCH_DURATION, 0.0, 1.0)
                frame.scale = Vector2.ONE * (1.0 + PUNCH_AMPLITUDE * sin(t * PI))
                if t >= 1.0:
                        frame.scale = Vector2.ONE
                        _punch_times.erase(frame)
                else:
                        _punch_times[frame] = elapsed


# ════════════════════════════════════════════════════════════════════
#  ПУБЛИЧНЫЙ API
# ════════════════════════════════════════════════════════════════════

## Задать предметы персонажа (вызывается меню при открытии терминала).
## Первый предмет становится ставкой по умолчанию (без звука и пружины).
func setup_items(items: Array[TerminalLootEntry]) -> void:
        _locked = false
        _selected = null
        _punch_times.clear()
        _rebuild(items)
        if not _items.is_empty():
                _select(_items[0], true)


## Выбранный предмет (ставка).
func current_entry() -> TerminalLootEntry:
        return _selected


## Пружина рамки выбора выбранного предмета (как при выпадении приза).
func punch_selection() -> void:
        var slot := _slot_for_entry(_selected)
        if slot != null:
                _punch(slot.get_node_or_null("SelectedFrame") as TextureRect)


## Блокировка кликов (пока крутится рулетка выбора быть не должно).
func set_locked(locked: bool) -> void:
        _locked = locked


## Заменить предмет-ставку выпавшим: обновляется слот и список; если
## заменённый предмет был выбран — выбор остаётся на его слоте (теперь
## там лежит новый предмет).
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


## Очистить ряд (при закрытии меню).
func clear() -> void:
        _locked = false
        _selected = null
        _punch_times.clear()
        _rebuild([])


# ════════════════════════════════════════════════════════════════════
#  ВЫБОР СТАВКИ
# ════════════════════════════════════════════════════════════════════

func _on_slot_gui_input(event: InputEvent, index: int) -> void:
        if _locked or _items.is_empty():
                return
        if event is InputEventMouseButton:
                var button := event as InputEventMouseButton
                if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
                        _select(_items[index], false)
                        accept_event()


## Смена ставки: рамка переезжает на выбранный слот с пружиной и звуком
## редкости (как при выпадении приза). silent — без звука и пружины
## (первичный выбор при открытии терминала).
func _select(entry: TerminalLootEntry, silent: bool) -> void:
        if entry == null or entry == _selected:
                return
        _selected = entry
        # Рамка выбора видна ТОЛЬКО над выбранным слотом.
        for slot in _slots:
                var frame := slot.get_node_or_null("SelectedFrame") as TextureRect
                if frame != null:
                        frame.visible = slot.get_meta(&"entry") == entry
        if not silent:
                var frame := _slot_for_entry(entry).get_node_or_null("SelectedFrame") as TextureRect
                _punch(frame)
                if entry.rarity != null:
                        Sfx.play_stream(entry.rarity.drop_sound)
        selection_changed.emit(entry)


# ════════════════════════════════════════════════════════════════════
#  СЛОТЫ
# ════════════════════════════════════════════════════════════════════

func _rebuild(items: Array[TerminalLootEntry]) -> void:
        for child in get_children():
                remove_child(child)
                child.queue_free()
        _slots.clear()
        _items = items.duplicate()
        if _items.is_empty():
                return

        # Ряд центрируется: ширина равна числу предметов, сколько бы их ни было.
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

        # Задник редкости: между рамкой слота и иконкой предмета.
        var backdrop := TextureRect.new()
        backdrop.name = "RarityBackdrop"
        backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
        backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        backdrop.stretch_mode = TextureRect.STRETCH_SCALE
        backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(backdrop)

        # Иконка предмета.
        var icon := TextureRect.new()
        icon.name = "Icon"
        icon.set_anchors_preset(Control.PRESET_FULL_RECT)
        icon.offset_left = ICON_INSET
        icon.offset_top = ICON_INSET
        icon.offset_right = - ICON_INSET
        icon.offset_bottom = - ICON_INSET
        icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(icon)

        # Рамка выбора: нахлёст за края слота, видна только на выбранном.
        var frame_size := slot_size + Vector2(FRAME_OVERHANG, FRAME_OVERHANG) * 2.0
        var selected_frame := TextureRect.new()
        selected_frame.name = "SelectedFrame"
        selected_frame.texture = selected_frame_texture
        selected_frame.position = - Vector2(FRAME_OVERHANG, FRAME_OVERHANG)
        selected_frame.size = frame_size
        selected_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        selected_frame.stretch_mode = TextureRect.STRETCH_SCALE
        selected_frame.pivot_offset = frame_size / 2.0
        selected_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
        selected_frame.visible = false
        slot.add_child(selected_frame)

        return slot


func _set_slot_item(slot: Control, entry: TerminalLootEntry) -> void:
        slot.set_meta(&"entry", entry)

        var icon := slot.get_node_or_null("Icon") as TextureRect
        if icon:
                icon.texture = entry.icon if entry != null else null

        var backdrop := slot.get_node_or_null("RarityBackdrop") as TextureRect
        if backdrop == null:
                return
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


## Пружина рамки (используется и при смене ставки, и при замене приза).
func _punch(frame: TextureRect) -> void:
        if frame == null:
                return
        _punch_times[frame] = 0.0
