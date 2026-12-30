class_name Menu extends Control
const FREEZE_DURATION := 0.35
const THAW_DURATION := 0.45
const FROZEN_MENUS: Array[MenuEvents.Type] = [
	MenuEvents.Type.PAUSE, MenuEvents.Type.TERMINAL, MenuEvents.Type.GAMEOVER,
]
const HOLD_MENUS: Array[MenuEvents.Type] = [MenuEvents.Type.SETTINGS, MenuEvents.Type.STATISTICS]
@onready var _menus: Dictionary[MenuEvents.Type, MenuScreen] = {
	MenuEvents.Type.MAIN: $CanvasLayer/MainMenu,
	MenuEvents.Type.INGAME: $CanvasLayer/InGameMenu,
	MenuEvents.Type.PAUSE: $CanvasLayer/PauseMenu,
	MenuEvents.Type.SETTINGS: $CanvasLayer/SettingsMenu,
	MenuEvents.Type.STATISTICS: $CanvasLayer/StatisticsMenu,
	MenuEvents.Type.GAMEOVER: $CanvasLayer/GameoverMenu,
	MenuEvents.Type.TERMINAL: $CanvasLayer/TerminalMenu,
}

var _base: MenuEvents.Type = MenuEvents.Type.MAIN
var _stack: Array[MenuEvents.Type] = []
var _leaving := false


func _ready() -> void:
	MenuEvents.menu_requested.connect(_on_menu_requested)
	GameEvents.game_mode_selected.connect(_on_game_mode_selected)
	MenuEvents.menu_back_requested.connect(_on_menu_back_requested)
	TimeScale.froze.connect(_on_time_scale_froze)
	GameEvents.quit_requested.connect(_on_quit_requested)
	GameEvents.restart_requested.connect(_on_restart_requested)
	GameEvents.world_evaporated.connect(_on_world_evaporated)
	for id in _menus:
		_menus[id].snap_visible(false)
	_menus[_base].set_target(true)
	get_tree().paused = false
	TimeScale.time_scale = 1.0
	GameEvents.gameplay_locked.emit()


## Выбор режима — единственная точка старта игры: разблокируем геймплей
## (спавн врагов, управление) и открываем HUD. Из главного меню и его
## подменю (настройки, статистика) мир по-прежнему не стартует.
func _on_game_mode_selected(_mode: StringName) -> void:
	if _leaving:
		return
	GameEvents.gameplay_unlocked.emit()
	_base = MenuEvents.Type.INGAME
	_stack.clear()
	_apply()


func _on_menu_requested(type: MenuEvents.Type) -> void:
	if type == MenuEvents.Type.NONE or _leaving or type == _base:
		return
	_stack.append(_base)
	_base = type
	_apply()


func _on_menu_back_requested() -> void:
	if _leaving:
		return
	var target: MenuEvents.Type = _stack.pop_back() if not _stack.is_empty() else _fallback_menu()
	if target == MenuEvents.Type.NONE or target == _base:
		return
	_base = target
	_apply()


func _fallback_menu() -> MenuEvents.Type:
	match _base:
		MenuEvents.Type.PAUSE, MenuEvents.Type.TERMINAL:
			return MenuEvents.Type.INGAME
		_:
			return MenuEvents.Type.MAIN


func _apply() -> void:
	for id in _menus:
		_menus[id].set_target(id == _base)
	_apply_time_state()


func _apply_time_state() -> void:
	var below: MenuEvents.Type = _stack.back() if not _stack.is_empty() else MenuEvents.Type.NONE
	var should_freeze: bool = _base in FROZEN_MENUS \
			or (_base in HOLD_MENUS and below in FROZEN_MENUS)
	if should_freeze:
		if get_tree().paused:
			return
		TimeScale.pause(FREEZE_DURATION)
	else:
		get_tree().paused = false
		TimeScale.resume(THAW_DURATION)


func _on_time_scale_froze() -> void:
	if _base in FROZEN_MENUS or (_base in HOLD_MENUS and not _stack.is_empty()
			and _stack.back() in FROZEN_MENUS):
		get_tree().paused = true


func _on_quit_requested() -> void:
	_fade_menus_and_evaporate()


func _on_restart_requested() -> void:
	_fade_menus_and_evaporate()


func _fade_menus_and_evaporate() -> void:
	if _leaving:
		return
	_leaving = true
	_base = MenuEvents.Type.NONE
	_stack.clear()
	for id in _menus:
		_menus[id].set_target(false)
	GameEvents.world_evaporate_requested.emit()


func _on_world_evaporated() -> void:
	TimeScale.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
