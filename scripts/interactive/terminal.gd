class_name Terminal extends Node2D
## Терминал-автомат: игрок взаимодействует (E) — открывается меню колеса.
## Терминал владеет ДАННЫМИ и ПРАВИЛАМИ (что может выпасть, сколько попыток,
## что происходит при выборе), меню и колесо — только отображение.
##
## Поток:
##   1. interact() -> меню терминала открывается, колесо сразу крутится
##      (первый прокрут бесплатный и попытку не расходует);
##   2. Retry: пока есть бесплатные попытки (free_attempts) — колесо крутится
##      снова; когда они кончились — попытка уходит в рекламную ветку
##      (_handle_ad_retry, сейчас пустая заглушка);
##   3. Select: терминал спавнит выбранную сцену рядом с собой, играет звук
##      и закрывает меню.
##
## Все предметы и вероятности настраиваются в инспекторе: loot_table
## (сцена + иконка + вероятность + редкость + звук выпадения на запись).

const GROUP := &"terminal"

@export_group("Loot Table")
## Таблица выпадения: что может выпасть из терминала. Редкость и звук
## выпадения задаются в самой записи (TerminalLootEntry).
@export var loot_table: Array[TerminalLootEntry] = []

@export_group("Attempts")
## Бесплатные попытки прокрутки за одно открытие терминала. Дальше попытки
## считаются рекламными (см. _handle_ad_retry).
@export_range(0, 100, 1) var free_attempts: int = 2

## Осталось бесплатных попыток в текущей сессии (сбрасывается на open()).
var _attempts_left: int = 0

@onready var _interactive_area: Area2D = $"Area2D (Interactive)"

## Терминал одноразовый: после выдачи предмета активироваться снова нельзя.
var _consumed := false

## Точка спавна предмета: Marker2D на сцене терминала
## (имя узла: "Marker2D (Item Spawn)"). Если маркера нет — предмет
## появится прямо в позиции терминала.
@onready var _item_spawn_marker: Marker2D = $"Marker2D (Item Spawn)"

func _ready() -> void:
				add_to_group(GROUP)


func interact() -> void:
				if _consumed:
								return
				_attempts_left = free_attempts
				MenuEvents.menu_requested.emit(MenuEvents.Type.TERMINAL, false)


# ════════════════════════════════════════════════════════════════════
#  ПУБЛИЧНЫЙ API ДЛЯ МЕНЮ (меню ничего не решает само)
# ════════════════════════════════════════════════════════════════════

## Игрок просит ещё прокрут. Возвращает true, если попытка выдана
## (меню может крутить колесо), false — если попытка ушла в рекламную ветку.
func consume_retry() -> bool:
				if _attempts_left > 0:
								_attempts_left -= 1
								return true
				_handle_ad_retry()
				return false


## Игрок подтвердил выбор предмета. Спавним сцену рядом с терминалом
## и закрываем меню (возврат к игровому HUD).
func grant_item(entry: TerminalLootEntry) -> void:
				if entry == null or entry.scene == null:
								push_warning("Terminal: запись таблицы без сцены — предмет не выдан")
								_close_menu()
								return
				_spawn_item(entry)
				_consume()
				_close_menu()


func attempts_left() -> int:
				return _attempts_left


# ════════════════════════════════════════════════════════════════════
#  РЕКЛАМНАЯ ВЕТКА (заглушка)
# ════════════════════════════════════════════════════════════════════

## Бесплатные попытки кончились — попытка считается рекламной.
## Сейчас ветка ничего не делает. Сюда же встанет показ рекламы:
## после успешного просмотра достаточно вызвать то, что вызывает
## прокрут колеса (например, wheel.spin() через меню).
func _handle_ad_retry() -> void:
				pass # TODO(ads): показ рекламы и повторная прокрутка после неё.


# ════════════════════════════════════════════════════════════════════
#  ВНУТРЕННЕЕ
# ════════════════════════════════════════════════════════════════════

## Одноразовость: снимаем с детекта (мониторимая область и слой),
## выпадаем из группы терминалов и сообщаем генератору — он растворит
## терминал в глитчах и удалит со сцены.
func _consume() -> void:
				_consumed = true
				remove_from_group(GROUP)
				if _interactive_area != null:
								_interactive_area.monitorable = false
								_interactive_area.collision_layer = 0
				GameEvents.terminal_consumed.emit()


func _spawn_item(entry: TerminalLootEntry) -> void:
				var node := entry.scene.instantiate()
				var parent := get_tree().current_scene
				if parent == null:
								parent = get_parent()
				parent.add_child(node)
				if node is Node2D:
						(node as Node2D).global_position = _item_spawn_marker.global_position


func _close_menu() -> void:
				MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME, false)
