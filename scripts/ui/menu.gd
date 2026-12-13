class_name Menu extends Control

@onready var _main_menu: MainMenu = $"MainMenu"
@onready var _ingame_menu: InGameMenu = $"InGameMenu"
@onready var _pause_menu: PauseMenu = $"PauseMenu"
@onready var _settings_menu: SettingsMenu = $"SettingsMenu"
@onready var _statistics_menu: StatisticsMenu = $"StatisticsMenu"
@onready var _gameover_menu: GameoverMenu = $"GameoverMenu"
@onready var _terminal_menu: TerminalMenu = $"TerminalMenu"

func _ready() -> void:
	_main_menu.set_visibility(true)
	_ingame_menu.set_visibility(false)
	_pause_menu.set_visibility(false)
	_settings_menu.set_visibility(false)
	_statistics_menu.set_visibility(false)
	_gameover_menu.set_visibility(false)
	_terminal_menu.set_visibility(false)
