class_name Menu extends Control
const FREEZE_DURATION := 0.35
const THAW_DURATION := 0.45
@onready var _menus: Dictionary[MenuEvents.Type, MenuScreen] = {
		MenuEvents.Type.MAIN: $MainMenu,
		MenuEvents.Type.INGAME: $InGameMenu,
		MenuEvents.Type.PAUSE: $PauseMenu,
		MenuEvents.Type.SETTINGS: $SettingsMenu,
		MenuEvents.Type.STATISTICS: $StatisticsMenu,
		MenuEvents.Type.GAMEOVER: $GameoverMenu,
		MenuEvents.Type.TERMINAL: $TerminalMenu,
}
@onready var _paused_menus: Array[MenuEvents.Type] = [
		MenuEvents.Type.PAUSE, MenuEvents.Type.TERMINAL, MenuEvents.Type.GAMEOVER
]

var _base: MenuEvents.Type = MenuEvents.Type.MAIN
var _overlay: MenuEvents.Type = MenuEvents.Type.NONE
var _leaving := false
var _gameplay_locked := true


func _ready() -> void:
		MenuEvents.menu_requested.connect(_on_menu_requested)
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


func _on_menu_requested(type: MenuEvents.Type, overlay := false) -> void:
		if type == MenuEvents.Type.NONE or _leaving:
				return
		if overlay:
				_toggle_overlay(type)
		else:
				_open_base(type)


func _open_base(type: MenuEvents.Type) -> void:
		_base = type
		_overlay = MenuEvents.Type.NONE
		_apply()


func _toggle_overlay(type: MenuEvents.Type) -> void:
		_overlay = MenuEvents.Type.NONE if _overlay == type else type
		_apply()


func _apply() -> void:
		for id in _menus:
				_menus[id].set_target(id == _base or id == _overlay)
		_apply_time_state()


func _apply_time_state() -> void:
		if _gameplay_locked and _base != MenuEvents.Type.MAIN:
				_gameplay_locked = false
				GameEvents.gameplay_unlocked.emit()
		var should_freeze: bool = _base in _paused_menus
		if should_freeze:
				if get_tree().paused:
						return
				TimeScale.pause(FREEZE_DURATION)
		else:
				get_tree().paused = false
				TimeScale.resume(THAW_DURATION)


func _on_time_scale_froze() -> void:
		if _base in _paused_menus:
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
		_overlay = MenuEvents.Type.NONE
		for id in _menus:
				_menus[id].set_target(false)
		GameEvents.world_evaporate_requested.emit()


func _on_world_evaporated() -> void:
		TimeScale.time_scale = 1.0
		get_tree().paused = false
		get_tree().reload_current_scene()
