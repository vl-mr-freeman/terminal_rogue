class_name TerminalWheel extends Control
## Колесо предметов терминала — ТОЛЬКО отображение: лента слотов, прокрут,
## тики и звуки. Данные (таблица выпадения, редкости) и правила (попытки,
## выдача предмета) лежат в Terminal, меню — тонкий слой в TerminalMenu.
##
## Геометрия: колесо показывает ровно visible_slots (5) ПОЛНЫХ ячеек
## размером slot_size (42x42). Окно с обрезкой строится в коде ровно на
## 5 ячеек и центрируется, поэтому подсветка (TextureRect Selected 46x46)
## всегда накрывает центральную ячейку — размер подсветки на геометрию
## слотов не влияет. Слот собирается слоями: рамка слота -> задник редкости
## -> иконка предмета.
##
## Верхний ряд выбора ставки — отдельный класс TerminalInventoryRow:
## выбора там больше не колесо, а кликабельный ряд предметов.

signal spin_started
signal spin_finished(entry: TerminalLootEntry)

@export_group("Wheel")
## Размер одной ячейки (должен совпадать с размером текстуры слота item.png).
@export var slot_size: Vector2 = Vector2(42, 42)
## Зазор между слотами по горизонтали (пиксели).
@export_range(0, 32, 1) var slot_gap: int = 4
## Сколько полных ячеек видно в окне колеса.
@export_range(1, 11, 2) var visible_slots: int = 5
## Длина ленты слотов (слоты заполняются случайными предметами).
@export_range(10, 200, 1) var strip_length: int = 40
## Время одной прокрутки (сек).
@export_range(0.5, 10.0, 0.1) var spin_duration: float = 3.5
## Минимальное и максимальное число ячеек, которое пролетает прокрутка.
@export_range(1, 100, 1) var min_spin_steps: int = 15
@export_range(1, 100, 1) var max_spin_steps: int = 25
## Текстура рамки слота (item.png). Рамка — нижний слой слота.
@export var slot_frame_texture: Texture2D

@export_group("Audio")
## Звук старта прокрутки.
@export var spin_sound: AudioStream
## Звук тика на каждую пройденную ячейку.
@export var tick_sound: AudioStream

## Отступ иконки внутри слота (внутрь от рамки).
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
        # Окно с обрезкой ровно на visible_slots ячеек, по центру колеса.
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


# ════════════════════════════════════════════════════════════════════
#  ПУБЛИЧНЫЙ API
# ════════════════════════════════════════════════════════════════════

## Задать содержимое колеса (вызывается меню при открытии терминала и при
## смене ставки). Редкость каждого предмета берётся из самой записи
## (TerminalLootEntry.rarity). Категория пула строго равна категории ставки.
func setup(entries: Array[TerminalLootEntry]) -> void:
        _entries = entries
        _kill_spin()
        _rebuild_strip()
        _center_index = _slots.size() / 2
        _apply_offset_for_center()


## Прокрутить колесо к результату, выбранному терминалом.
func spin(result: TerminalLootEntry) -> void:
        if _spinning:
                return
        if _entries.is_empty():
                push_warning("TerminalWheel: таблица выпадения пуста — крутить нечего")
                return
        _kill_spin()
        _ensure_strip_room()

        var target := _center_index + randi_range(min_spin_steps, max_spin_steps)
        _set_slot_item(_slots[target], result)
        _begin_spin(target)


func is_spinning() -> bool:
        return _spinning


## Предмет в выделенной (центральной) ячейке.
func current_entry() -> TerminalLootEntry:
        if _center_index < 0 or _center_index >= _slots.size():
                return null
        return _slots[_center_index].get_meta(&"entry") as TerminalLootEntry


## Остановить анимацию (например, при закрытии меню).
func stop() -> void:
        _kill_spin()


func _process(_delta: float) -> void:
        if not _spinning:
                return
        _spin_elapsed += RealTime.delta(self)
        var t := clampf(_spin_elapsed / maxf(spin_duration, 0.01), 0.0, 1.0)
        var eased := 1.0 - pow(1.0 - t, 4.0)  # TRANS_QUART + EASE_OUT
        _apply_strip_x(lerpf(_spin_from_x, _spin_to_x, eased))
        if t >= 1.0:
                set_process(false)
                _on_spin_finished(_spin_target)


# ════════════════════════════════════════════════════════════════════
#  ЗАПУСК ПРОКРУТКИ (общий движок для этого колеса и наследников)
# ════════════════════════════════════════════════════════════════════

## Анимация прокрутки ленты к ячейке target. Контент целевой ячейки
## заполняет вызывающий код; звук старта и сигнал — здесь.
func _begin_spin(target: int) -> void:
        _spinning = true
        _last_passed_cell = _center_index
        spin_started.emit()
        _play(spin_sound)

        # Анимация вручную по РЕАЛЬНОМУ времени: терминал открывается
        # при остановленном Engine.time_scale, где Tween замер бы
        # на первом кадре прокрутки. Кривая — TRANS_QUART + EASE_OUT.
        _spin_from_x = _strip.position.x
        _spin_to_x = _strip_x_for_center(target)
        _spin_elapsed = 0.0
        _spin_target = target
        set_process(true)


func _on_spin_finished(target: int) -> void:
        _spinning = false
        _center_index = target
        var landed := current_entry()
        # Звук выпадения — момент, когда предмет остановился на рулетке.
        if landed != null and landed.rarity != null:
                _play(landed.rarity.drop_sound)
        spin_finished.emit(landed)


func _kill_spin() -> void:
        _spinning = false
        set_process(false)


# ════════════════════════════════════════════════════════════════════
#  ГЕОМЕТРИЯ
# ════════════════════════════════════════════════════════════════════

## Полный шаг ленты: ширина слота плюс зазор.
func _step() -> float:
        return slot_size.x + float(slot_gap)


func _layout_window() -> void:
        var window_size := Vector2(
                float(visible_slots) * slot_size.x + float(visible_slots - 1) * float(slot_gap),
                slot_size.y)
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
        # Слот index встаёт ровно в центр окна (под подсветкой).
        return _window.size.x / 2.0 - float(index) * _step() - slot_size.x / 2.0


func _apply_offset_for_center() -> void:
        _strip.position.x = _strip_x_for_center(_center_index)


## Лента конечна: если прокрутке не хватает ячеек — тихо переносим
## центральную позицию ближе к началу (содержимое случайное, скачок незаметен).
## Если шагов всё равно не хватает — достраиваем ленту до нужной длины.
func _ensure_strip_room() -> void:
        if _center_index + max_spin_steps < _slots.size() - 1:
                return
        _center_index = mini(_slots.size() / 4, 8)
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


# ════════════════════════════════════════════════════════════════════
#  СЛОТЫ
# ════════════════════════════════════════════════════════════════════

func _create_slot() -> TextureRect:
        var slot := TextureRect.new()
        slot.custom_minimum_size = slot_size
        slot.size = slot_size
        slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        slot.stretch_mode = TextureRect.STRETCH_SCALE
        slot.texture = slot_frame_texture
        slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.use_parent_material = true

        # Задник редкости: между рамкой слота и иконкой предмета.
        var backdrop := TextureRect.new()
        backdrop.name = "RarityBackdrop"
        backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
        backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        backdrop.stretch_mode = TextureRect.STRETCH_SCALE
        backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
        slot.add_child(backdrop)

        # Иконка предмета — верхний слой.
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


# ════════════════════════════════════════════════════════════════════
#  ПРОКРУТ
# ════════════════════════════════════════════════════════════════════

func _apply_strip_x(value: float) -> void:
        _strip.position.x = value
        # Тик на каждую пройденную ячейку ленты.
        var cell := int(floor((_window.size.x / 2.0 - value) / _step()))
        if cell != _last_passed_cell:
                _last_passed_cell = cell
                _play(tick_sound)


# ════════════════════════════════════════════════════════════════════
#  НАПОЛНИТЕЛЬ ЛЕНТЫ И ЗВУК
# ════════════════════════════════════════════════════════════════════

func _roll_weighted_entry() -> TerminalLootEntry:
        # Наполнитель ленты — случайные предметы пула (равномерно, без весов:
        # результат прокрутки выбирает терминал, а не эта лента).
        if _entries.is_empty():
                return null
        return _entries.pick_random() as TerminalLootEntry


func _play(stream: AudioStream) -> void:
        if stream != null:
                Sfx.play_stream(stream)
