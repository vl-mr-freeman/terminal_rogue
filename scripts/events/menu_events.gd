extends Node

enum Type { NONE, MAIN, INGAME, PAUSE, SETTINGS, STATISTICS, GAMEOVER, TERMINAL }

signal menu_requested(type: Type, overlay: bool)


func emit_menu_requested(type: Type, overlay := false) -> void:
	menu_requested.emit(type, overlay)
