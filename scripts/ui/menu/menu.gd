class_name Menu extends Control

@export var director: Director # TODO: Remove after PlayerEvents integration

@onready var _menus : Dictionary[MenuEvents.Type, MenuScreen] = {
	MenuEvents.Type.MAIN: $MainMenu,
	MenuEvents.Type.INGAME: $InGameMenu,
	MenuEvents.Type.PAUSE: $PauseMenu,
	MenuEvents.Type.SETTINGS: $SettingsMenu,
	MenuEvents.Type.STATISTICS: $StatisticsMenu,
	MenuEvents.Type.GAMEOVER: $GameoverMenu,
	MenuEvents.Type.TERMINAL: $TerminalMenu,
}

@onready var _paused_menus := [MenuEvents.Type.PAUSE, MenuEvents.Type.GAMEOVER]

var _base := MenuEvents.Type.MAIN
var _overlay := MenuEvents.Type.NONE

func _ready() -> void:
		MenuEvents.menu_requested.connect(_on_menu_requested)
		_apply()

func _on_menu_requested(type: MenuEvents.Type) -> void:
		if type == MenuEvents.Type.NONE:
				return
		if type in [MenuEvents.Type.SETTINGS, MenuEvents.Type.STATISTICS]:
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
				_menus[id].set_visibility(id == _base or id == _overlay)
		get_tree().paused = _base in _paused_menus
