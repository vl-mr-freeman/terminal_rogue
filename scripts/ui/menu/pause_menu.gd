class_name PauseMenu extends MenuScreen


func _on_touch_screen_button_quit_released() -> void:
	GameEvents.emit_quit_requested()


func _on_touch_screen_button_settings_released() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.SETTINGS, true)


func _on_touch_screen_button_resume_released() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.INGAME, false)
