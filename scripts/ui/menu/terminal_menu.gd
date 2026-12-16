class_name TerminalMenu extends MenuScreen
## Экран меню терминала — тонкий слой отображения.
## Данные и правила живут в Terminal (таблица выпадения, редкости,
## попытки, выдача предмета), колесо — в отдельном компоненте TerminalWheel.
##
## Поток: меню открылось -> терминал ищется по группе -> колесо получает
## таблицу и СРАЗУ крутится (первый прокрут бесплатный). Retry: меню
## спрашивает терминал consume_retry() — бесплатная попытка или рекламная
## ветка. Select: меню отдаёт терминалу выбранный предмет grant_item(),
## тот спавнит его и закрывает меню.

@onready var wheel: TerminalWheel = $"CanvasLayer/Wheel"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

var _terminal: Terminal


func _ready() -> void:
		wheel.spin_finished.connect(_on_wheel_spin_finished)


func set_visibility(value: bool) -> void:
		super(value)
		if value:
				_begin_session()
		else:
				wheel.stop()


func _begin_session() -> void:
		_terminal = get_tree().get_first_node_in_group(Terminal.GROUP) as Terminal
		if _terminal == null:
				push_warning("TerminalMenu: терминал не найден в группе '%s'" % Terminal.GROUP)
				return
		wheel.setup(_terminal.loot_table)
		wheel.spin()        # колесо крутится сразу, попытку не расходует


func _on_touch_screen_button_retry_pressed() -> void:
		if wheel.is_spinning() or _terminal == null:
				return
		# Решение о попытке принимает терминал: бесплатная — крутим,
		# иначе срабатывает рекламная ветка (сейчас ничего не делает).
		if _terminal.consume_retry():
				wheel.spin()


func _on_touch_screen_button_select_pressed() -> void:
		if wheel.is_spinning() or _terminal == null:
				return
		_terminal.grant_item(wheel.current_entry())


func _on_wheel_spin_finished(_entry: TerminalLootEntry) -> void:
		if selected_frame == null:
				return
		var punch := create_tween()
		selected_frame.pivot_offset = selected_frame.size / 2.0
		punch.tween_property(selected_frame, "scale", Vector2(1.12, 1.12), 0.08)
		punch.tween_property(selected_frame, "scale", Vector2.ONE, 0.12)
