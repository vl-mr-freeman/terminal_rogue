class_name TerminalInventoryWheel extends TerminalWheel
## Бесконечное колесо предметов персонажа (ставка терминала).
##
## Лента — уникальные предметы, которые ЕСТЬ у персонажа (оружие, пассивка,
## активная способность), повторяющиеся по кругу: ширина цикла равна числу
## уникальных предметов, поэтому даже при двух предметах окно всегда заполнено
## и ленту можно листать бесконечно в обе стороны.
##
## Выбор ставки: предмет под центральной подсветкой. Листание —
## перетаскиванием (мышь/тач) или колесом мыши; после отпускания лента
## доезжает до ближайшей ячейки, смена выбора — с той же анимацией и звуком
## выпадения, что и у приза (пружину рамки играет TerminalMenu по сигналу).
## Прокрут по кнопке Play (spin_hold) крутит ленту на полные циклы и
## возвращается к тому же предмету-ставке.

## Выбор сменился (после доводки ленты или прокрутки по Play).
signal selection_changed(entry: TerminalLootEntry)

## Длительность доводки ленты до ближайшей ячейки (сек).
const SNAP_DURATION := 0.15
## Кривая доводки — TRANS_CUBIC + EASE_OUT.
const SNAP_EASE_POWER := 3.0

## Центральная ячейка ленты всегда держится в диапазоне
## [_wrap_margin, _wrap_margin + items), слева и справа от окна остаётся
## запас ячеек — тогда циклический сдвиг ленты на ширину предметов
## (заворот) происходит незаметно.
var _wrap_margin := 7

var _items: Array[TerminalLootEntry] = []
var _last_selected: TerminalLootEntry

var _dragging := false
var _drag_start_pointer_x := 0.0
var _drag_start_strip_x := 0.0

var _snapping := false
var _snap_elapsed := 0.0
var _snap_from_x := 0.0
var _snap_to_x := 0.0
var _snap_target_cell := 0


func _process(_delta: float) -> void:
        # Прокрут по Play — общий движок базового класса.
        super._process(_delta)
        if not _snapping or _spinning:
                return
        _snap_elapsed += RealTime.delta(self)
        var t := clampf(_snap_elapsed / SNAP_DURATION, 0.0, 1.0)
        var eased := 1.0 - pow(1.0 - t, SNAP_EASE_POWER)
        _apply_strip_x(lerpf(_snap_from_x, _snap_to_x, eased))
        if t >= 1.0:
                _snapping = false
                set_process(false)
                _finish_snap()


# ════════════════════════════════════════════════════════════════════
#  ПУБЛИЧНЫЙ API
# ════════════════════════════════════════════════════════════════════

## Задать предметы персонажа (вызывается меню при открытии терминала).
func setup_items(items: Array[TerminalLootEntry]) -> void:
        _items = items.duplicate()
        _kill_spin()
        _stop_snap()
        _rebuild_strip()
        _center_index = _wrap_margin
        _apply_offset_for_center()
        _last_selected = current_entry()


## Прокрут по кнопке Play: лента делает несколько ПОЛНЫХ циклов и
## останавливается на том же предмете-ставке (контент ячеек не меняется).
func spin_hold() -> void:
        if _spinning or _items.is_empty():
                return
        _kill_spin()
        _stop_snap()
        _dragging = false
        _normalize_center()
        var cycles_min := maxi(1, ceili(float(min_spin_steps) / float(_items.size())))
        var cycles_max := maxi(cycles_min, ceili(float(max_spin_steps) / float(_items.size())))
        var cycles := randi_range(cycles_min, cycles_max)
        _begin_spin(_center_index + cycles * _items.size())


## Заменить предмет-ставку выпавшим: обновляется и список, и ВСЕ копии
## этого предмета на циклической ленте.
func replace_item(old_entry: TerminalLootEntry, new_entry: TerminalLootEntry) -> void:
        if old_entry == null or new_entry == null or old_entry == new_entry:
                return
        for i in range(_items.size()):
                if _items[i] == old_entry:
                        _items[i] = new_entry
        for slot in _slots:
                if slot.get_meta(&"entry") == old_entry:
                        _set_slot_item(slot, new_entry)
        if _last_selected == old_entry:
                _last_selected = new_entry


func stop() -> void:
        _stop_snap()
        _dragging = false
        super.stop()


func has_items() -> bool:
        return not _items.is_empty()


# ════════════════════════════════════════════════════════════════════
#  ЛИСТАНИЕ ВРУЧНУЮ (перетаскивание / колесо мыши)
# ════════════════════════════════════════════════════════════════════

func _gui_input(event: InputEvent) -> void:
        if _items.is_empty() or _spinning:
                return
        if event is InputEventMouseButton:
                var button := event as InputEventMouseButton
                if button.button_index == MOUSE_BUTTON_LEFT:
                        if button.pressed:
                                _begin_drag(button.position.x)
                        elif _dragging:
                                _end_drag()
                        accept_event()
                elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
                        _nudge(-1)
                        accept_event()
                elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
                        _nudge(1)
                        accept_event()
        elif event is InputEventMouseMotion and _dragging:
                var motion := event as InputEventMouseMotion
                _apply_strip_x(_drag_start_strip_x + motion.position.x - _drag_start_pointer_x)
                accept_event()


func _begin_drag(pointer_x: float) -> void:
        _stop_snap()
        _dragging = true
        _drag_start_pointer_x = pointer_x
        _drag_start_strip_x = _strip.position.x


func _end_drag() -> void:
        _dragging = false
        _start_snap(_snap_cell())


## Перелистнуть на одну ячейку (колесо мыши).
func _nudge(direction: int) -> void:
        if _snapping:
                return
        _start_snap(_snap_cell() + direction)


func _start_snap(target_cell: int) -> void:
        _snap_target_cell = target_cell
        _snap_from_x = _strip.position.x
        _snap_to_x = _strip_x_for_center(_snap_target_cell)
        _snap_elapsed = 0.0
        _snapping = true
        set_process(true)


func _stop_snap() -> void:
        _snapping = false


func _finish_snap() -> void:
        _center_index = _snap_target_cell
        _emit_selection_if_changed(true)


# ════════════════════════════════════════════════════════════════════
#  ЦИКЛИЧЕСКАЯ ЛЕНТА
# ════════════════════════════════════════════════════════════════════

## Лента: запас ячеек слева + один цикл предметов + запас справа.
func _rebuild_strip() -> void:
        for child in _strip.get_children():
                _strip.remove_child(child)
                child.queue_free()
        _slots.clear()

        var total := _wrap_margin * 2 + _items.size()
        for i in range(total):
                var slot := _create_slot()
                _strip.add_child(slot)
                slot.position = Vector2(float(i) * _step(), 0.0)
                _slots.append(slot)
                _set_slot_item(slot, _item_for_cell(i))


func _item_for_cell(cell: int) -> TerminalLootEntry:
        if _items.is_empty():
                return null
        return _items[posmod(cell - _wrap_margin, _items.size())]


## Держит центральную ячейку в рабочем диапазоне: лента сдвигается на
## ширину цикла предметов — картинка не меняется (содержимое повторяется).
func _normalize_center() -> void:
        if _items.is_empty():
                return
        var c := _center_cell_float()
        var normalized := float(_wrap_margin) \
                + fposmod(c - float(_wrap_margin), float(_items.size()))
        var delta_cells := c - normalized
        if is_zero_approx(delta_cells):
                return
        _shift_strip(delta_cells * _step())


## Сдвиг ленты (и всех активных анимационных концов) на delta_x пикселей.
func _shift_strip(delta_x: float) -> void:
        _strip.position.x += delta_x
        _spin_from_x += delta_x
        _spin_to_x += delta_x
        _snap_from_x += delta_x
        _snap_to_x += delta_x
        _last_passed_cell -= int(round(delta_x / _step()))
        _center_index = _center_cell()


# ════════════════════════════════════════════════════════════════════
#  ГЕОМЕТРИЯ И ВЫБОР
# ════════════════════════════════════════════════════════════════════

## Позиция ленты в «ячейках» под центром окна (базовая метрика тиков).
func _center_cell_float() -> float:
        return (_window.size.x / 2.0 - _strip.position.x) / _step()


func _center_cell() -> int:
        return int(floor(_center_cell_float()))


## Ближайшая к центру ячейка (метрика «слот по центру окна»).
func _snap_cell() -> int:
        var value := (_window.size.x / 2.0 - slot_size.x / 2.0 - _strip.position.x) / _step()
        return int(roundf(value))


func _apply_strip_x(value: float) -> void:
        if not _items.is_empty():
                # Заворот: центр ушёл из рабочего диапазона — сдвигаем ленту на цикл
                # (и подправляем концы активных анимаций, чтобы прокрут не дёрнулся).
                var c := (_window.size.x / 2.0 - value) / _step()
                var normalized := float(_wrap_margin) \
                        + fposmod(c - float(_wrap_margin), float(_items.size()))
                var delta_cells := c - normalized
                if not is_zero_approx(delta_cells):
                        value += delta_cells * _step()
                        _spin_from_x += delta_cells * _step()
                        _spin_to_x += delta_cells * _step()
                        _snap_from_x += delta_cells * _step()
                        _snap_to_x += delta_cells * _step()
                        _last_passed_cell -= int(round(delta_cells))
        super._apply_strip_x(value)
        _center_index = _center_cell()


func _on_spin_finished(target: int) -> void:
        _spinning = false
        _center_index = target
        _normalize_center()
        set_process(false)
        # Звук выпадения не играем: предмет-ставка не «выпадает», а заменяется
        # призом — звук приза играет нижнее колесо и TerminalMenu.
        spin_finished.emit(current_entry())


## Смена выбора после доводки/прокрутки: звук редкости нового предмета
## + сигнал меню (пружина рамки Selected).
func _emit_selection_if_changed(with_sound: bool) -> void:
        var entry := current_entry()
        if entry == null or entry == _last_selected:
                return
        _last_selected = entry
        if with_sound and entry.rarity != null:
                _play(entry.rarity.drop_sound)
        selection_changed.emit(entry)
