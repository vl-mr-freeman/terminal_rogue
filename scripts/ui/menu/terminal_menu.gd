class_name TerminalMenu extends MenuScreen
## Экран терминала: верхний РЯД выбора ставки + колесо приза + Play / Cancel.
##
##   - Верхний ряд (TerminalInventoryRow) — все уникальные предметы персонажа
##     кликабельными иконками; игрок НАЖИМАЕТ на предмет, и над ним появляется
##     рамка Selected. Это НЕ колесо: ряд никогда не прокручивается сам.
##   - Нижнее колесо (TerminalWheel) — рулетка приза, крутится ТОЛЬКО оно.
##   - Кнопка Play запускает прокрутку колеса приза; Cancel закрывает меню,
##     но пока прокрутка идёт, он не работает.
##   - После выпадения приза меню НЕ закрывается: игрок может сыграть ещё
##     раз. Предмет-ставка сразу заменяется выпавшим и в интерфейсе (ряд),
##     и у персонажа; обе рамки Selected «пружинят». Категории предметов
##     строги: выпасть может только предмет из группы ставки, никаких
##     весов категорий больше нет.

const PUNCH_DURATION := 0.2
const PUNCH_AMPLITUDE := 0.12

@onready var wheel: TerminalWheel = $"CanvasLayer/Wheel"
@onready var inventory_row: TerminalInventoryRow = $"CanvasLayer/InventoryRow"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

var _terminal: Terminal
## Приз, выбранный при нажатии Play (категория совпадает с категорией ставки).
var _offer: TerminalLootEntry
## Рамка колеса, «пружинящая» сейчас: TextureRect -> прошедшее время (сек).
var _punch_times: Dictionary = {}


func _ready() -> void:
        super._ready()
        wheel.spin_finished.connect(_on_wheel_spin_finished)
        inventory_row.selection_changed.connect(_on_inventory_selection_changed)


func open_for_terminal(terminal: Terminal) -> void:
        if wheel.is_spinning() or terminal == null:
                return
        _terminal = terminal
        MenuEvents.menu_requested.emit(MenuEvents.Type.TERMINAL, false)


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


## Пружина рамки колеса (рамка ряда пружинит сама, внутри TerminalInventoryRow).
func punch_frame(frame: TextureRect) -> void:
        frame.pivot_offset = frame.size / 2.0
        _punch_times[frame] = 0.0


func _on_show_started() -> void:
        if not is_instance_valid(_terminal):
                return
        wheel.stop()
        inventory_row.setup_items(_terminal.get_inventory_entries())


func _on_hide_started() -> void:
        wheel.stop()
        inventory_row.clear()
        _terminal = null
        _offer = null
        _punch_times.clear()
        selected_frame.scale = Vector2.ONE


func _on_touch_screen_button_play_pressed() -> void:
        if not is_instance_valid(_terminal) or wheel.is_spinning():
                return
        # Ставка — предмет, выбранный кликом в верхнем ряду.
        var bet := inventory_row.current_entry()
        if bet == null:
                return
        # Приз выбирается строго из группы ставки (весов категорий нет),
        # и это НЕ дубликат ставки: сам предмет-ставка исключён из пула.
        _offer = _terminal.roll_offer(bet.category, bet)
        if _offer == null:
                return
        # Пока крутится колесо — клики по ряду блокированы, Cancel не работает.
        inventory_row.set_locked(true)
        wheel.spin(_offer)
        if not wheel.is_spinning():
                inventory_row.set_locked(false)  # прокрутка не началась (пустой пул)


func _on_touch_screen_button_cancel_pressed() -> void:
        # Если прокрутка началась — Cancel не работает.
        if wheel.is_spinning():
                return
        MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME, false)


## Игрок кликнул другой предмет ставки: пружину и звук играет сам ряд.
## Колесо приза пересобирается под категорию новой ставки.
func _on_inventory_selection_changed(entry: TerminalLootEntry) -> void:
        if entry == null or not is_instance_valid(_terminal) or wheel.is_spinning():
                return
        _offer = null
        wheel.setup(_terminal.entries_for_category(entry.category))


func _on_wheel_spin_finished(_landed: TerminalLootEntry) -> void:
        inventory_row.set_locked(false)
        if not is_instance_valid(_terminal) or _offer == null:
                return
        # Приз выпал: пружина ОБЕИХ рамок — колеса и выбранного слота ряда.
        punch_frame(selected_frame)
        inventory_row.punch_selection()
        # Ставка сразу заменяется призом и в интерфейсе, и у персонажа.
        var bet := inventory_row.current_entry()
        if bet != null:
                inventory_row.replace_item(bet, _offer)
        _terminal.claim_replacement(_offer)
        _offer = null
        # Меню остаётся открытым: игрок может выбрать другую ставку
        # и сыграть ещё раз.
