class_name Terminal extends Node2D

func interact() -> void:
	print("HELLO")
	MenuEvents.menu_requested.emit(MenuEvents.Type.TERMINAL)
