class_name PauseMenu extends MenuScreen

func _on_touch_screen_button_quit_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.MAIN)
	get_tree().reload_current_scene()

func _on_touch_screen_button_settings_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.SETTINGS)

func _on_touch_screen_button_resume_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME)
