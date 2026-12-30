extends Node

enum Type { NONE, MAIN, INGAME, PAUSE, SETTINGS, STATISTICS, GAMEOVER, TERMINAL }

signal menu_requested(type: Type)

signal menu_back_requested


func emit_menu_requested(type: Type) -> void:
	menu_requested.emit(type)


func emit_menu_back_requested() -> void:
	menu_back_requested.emit()
