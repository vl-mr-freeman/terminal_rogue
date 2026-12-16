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

const PUNCH_DURATION := 0.2
const PUNCH_AMPLITUDE := 0.12

var _terminal: Terminal
var _punch_time := -1.0


func _ready() -> void:
				super._ready()
				wheel.spin_finished.connect(_on_wheel_spin_finished)


func _process(_delta: float) -> void:
				# Пунш подсветки по реальному времени: терминал открыт при
				# остановленном Engine.time_scale, Tween замер бы намертво.
				if _punch_time < 0.0:
								return
				_punch_time += RealTime.delta(self)
				var t := clampf(_punch_time / PUNCH_DURATION, 0.0, 1.0)
				var s := 1.0 + PUNCH_AMPLITUDE * sin(t * PI)
				selected_frame.scale = Vector2(s, s)
				if t >= 1.0:
								selected_frame.scale = Vector2.ONE
								_punch_time = -1.0


# Вызывается MenuScreen при начале появления/исчезновения экрана.
func _on_show_started() -> void:
				_begin_session()


func _on_hide_started() -> void:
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
				selected_frame.pivot_offset = selected_frame.size / 2.0
				_punch_time = 0.0
