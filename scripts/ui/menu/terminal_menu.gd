class_name TerminalMenu extends MenuScreen
## Терминал. Пять колонок-колёс собраны прямо в menu_terminal.tscn - по одной
## на каждый слот инвентаря (2 оружия, 2 пассивки, 1 активка), общая рамка
## среднего ряда - тоже узел сцены. Код интерфейс не создаёт: никаких preload,
## instantiate и пересборок. Код только заполняет колёса предметами, крутит
## выбранное колесо и выдаёт выпавший предмет.

const Category = TerminalLootEntry.Category
const Result = TerminalLootEntry.Result
const WEAPON_SLOTS := 2
const PASSIVE_SLOTS := 2
const ACTIVE_SLOTS := 1

@onready var _rolls_label: Label = $"PanelContainer/MarginContainer/VBoxContainer/Control (Title Bar)/HBoxContainer (Rolls)/Label (Rolls Left)"
@onready var _wheels_box: Control = $"PanelContainer/MarginContainer/VBoxContainer/Wheels Root/HBoxContainer (Wheels)"
@onready var _center_frame: NinePatchRect = $"PanelContainer/MarginContainer/VBoxContainer/Wheels Root/Frame (Center)"
@onready var _panel: PanelContainer = $"PanelContainer"

var _terminal: Terminal
var _recipient: PlayerLootApplier
var _slots: Array[Dictionary] = []  # {category, entry, index} - индекс внутри категории
var _wheels: Array[TerminalWheel] = []
var _pending: Dictionary = {}  # wheel -> оффер, чьё колесо сейчас крутится
var _selected_wheel := -1
var _punch: FramePunch


func _ready() -> void:
		super._ready()
		_punch = FramePunch.new()
		add_child(_punch)
		for child in _wheels_box.get_children():
				var wheel := child as TerminalWheel
				if wheel == null:
						continue
				_wheels.append(wheel)
				wheel.spin_finished.connect(_on_wheel_spin_finished.bind(wheel))
				wheel.gui_input.connect(_on_wheel_gui_input.bind(_wheels.size() - 1))
		GameEvents.terminal_requested.connect(_on_terminal_requested)
		# Панель подстраивается под разрешение: при смене размера окна
		# масштаб пересчитывается, при старте - отложенно после первой раскладки.
		get_viewport().size_changed.connect(_adapt_panel)
		_adapt_panel.call_deferred()


func _on_terminal_requested(terminal: Terminal) -> void:
		if not is_instance_valid(terminal):
				return
		if _terminal or not _pending.is_empty():
				_clear_session()
		_recipient = _player_applier()
		if not _recipient:
				return
		_terminal = terminal
		_terminal.tree_exiting.connect(_cancel_session)
		_recipient.tree_exiting.connect(_cancel_session)
		_refresh_slots()
		_setup_wheels()
		_update_rolls()
		MenuEvents.emit_menu_requested(MenuEvents.Type.TERMINAL)


func set_target(value: bool) -> void:
		if not value and (_terminal or not _pending.is_empty()):
				_clear_session()
		super.set_target(value)


func _refresh_slots() -> void:
		_slots.clear()
		_fill_slots(Category.WEAPON, WEAPON_SLOTS)
		_fill_slots(Category.PASSIVE, PASSIVE_SLOTS)
		_fill_slots(Category.ACTIVE, ACTIVE_SLOTS)


func _fill_slots(category: Category, count: int) -> void:
		for i in count:
				_slots.append({
						category = category,
						entry = _entry_for(category, i),
						index = i,
				})


func _entry_for(category: Category, index: int) -> TerminalLootEntry:
		if not is_instance_valid(_terminal) or not is_instance_valid(_recipient):
				return null
		for entry in _terminal.loot_table:
				if entry and _recipient.matches(category, index, entry):
						return entry
		return null


func _entries_for_slot(index: int) -> Array[TerminalLootEntry]:
		return _terminal.entries_for_category(_slots[index].category)


func _setup_wheels() -> void:
		_pending.clear()
		for i in _wheels.size():
				if i < _slots.size():
						# По середине каждой колонки - текущий предмет этого слота.
						_wheels[i].setup(_entries_for_slot(i), _slots[i].entry)
		_select_wheel(_wheels.size() / 2)


func _adapt_panel() -> void:
		# Панель масштабируется целым числом к доступному разрешению:
		# пиксели остаются чёткими, контент не обрезается и не плывёт.
		var view := get_viewport_rect().size
		var min_size := _panel.get_combined_minimum_size()
		var fit := minf(view.x / maxf(min_size.x, 1.0), view.y / maxf(min_size.y, 1.0))
		var factor := clampf(floorf(fit), 1.0, 4.0)
		_panel.pivot_offset = min_size / 2.0
		_panel.scale = Vector2.ONE * factor


func _select_wheel(index: int) -> void:
		_selected_wheel = index
		for i in _wheels.size():
				# Полная рамка подсвечивает выбранную колонку, у остальных
				# колонок остаются видимыми только средние предметы.
				_wheels[i].set_selected(i == index)


func _on_wheel_gui_input(event: InputEvent, index: int) -> void:
		if event is InputEventMouseButton:
				var button := event as InputEventMouseButton
				if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
						_select_wheel(index)
						accept_event()


func _on_button_dice_pressed() -> void:
		if not is_instance_valid(_terminal) or _selected_wheel < 0 or _selected_wheel >= _wheels.size():
				return
		if not is_instance_valid(_recipient) or _player_applier() != _recipient or _terminal.is_queued_for_deletion():
				_cancel_session()
				return
		# Крутится только одна колонка: пока любая из них в прокрутке, новый спин запрещён.
		for any_wheel in _wheels:
				if is_instance_valid(any_wheel) and any_wheel.is_spinning():
						return
		var wheel := _wheels[_selected_wheel]
		if not is_instance_valid(wheel):
				return
		if _terminal.spins_left <= 0:
				_show_ad_placeholder()
				return
		var slot: Dictionary = _slots[_selected_wheel]
		var offer := _terminal.roll_offer(slot.category, slot.entry, slot.index, _recipient)
		if offer == null:
				return
		if not _terminal.start_spin(offer):
				_terminal.cancel_offer(offer)
				return
		_pending[wheel] = offer
		wheel.spin(offer)
		_update_rolls()


func _on_wheel_spin_finished(landed: TerminalLootEntry, wheel: TerminalWheel) -> void:
		var offer: TerminalLootEntry = _pending.get(wheel)
		_pending.erase(wheel)
		if offer == null or not is_instance_valid(_terminal) or not is_instance_valid(_recipient):
				return
		var index := _wheels.find(wheel)
		if index < 0 or index >= _slots.size():
				return
		if landed != offer:
				# Выпал не тот предмет - оффер сгорает, колесо показывает выпавшее.
				_terminal.cancel_offer(offer)
				return
		var slot: Dictionary = _slots[index]
		var result := _terminal.claim_offer(offer, slot.entry, slot.index)
		if result == Result.GRANTED:
				# Слот обновлён без пересборки колеса: по середине уже стоит
				# выпавший (новый) предмет.
				slot.entry = _entry_for(slot.category, slot.index)
				_slots[index] = slot
				wheel.play_reward(offer)
				_punch.punch(_center_frame)


func _show_ad_placeholder() -> void:
		push_warning("TerminalMenu: no free spins left, ad placeholder")
		_punch.punch(_center_frame)


func _update_rolls() -> void:
		var spins: int = _terminal.spins_left if is_instance_valid(_terminal) else 0
		_rolls_label.text = "%d" % spins


func _cancel_session() -> void:
		_clear_session()
		if is_inside_tree():
				MenuEvents.emit_menu_back_requested()


func _clear_session() -> void:
		for wheel in _wheels:
				if is_instance_valid(wheel):
						wheel.stop()
		_pending.clear()
		if is_instance_valid(_terminal):
				_terminal.cancel_offer()
				if _terminal.tree_exiting.is_connected(_cancel_session):
						_terminal.tree_exiting.disconnect(_cancel_session)
		if is_instance_valid(_recipient):
				if _recipient.tree_exiting.is_connected(_cancel_session):
						_recipient.tree_exiting.disconnect(_cancel_session)
		_recipient = null
		_terminal = null
		_punch.clear()


func _player_applier() -> PlayerLootApplier:
		for node in get_tree().get_nodes_in_group("Player"):
				if node is CharacterBody2D and not node.is_queued_for_deletion():
						return node.get_node_or_null("PlayerLootApplier") as PlayerLootApplier
		return null


func _on_button_close_pressed() -> void:
		_cancel_session()
