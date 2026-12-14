class_name MainMenu extends MenuScreen

func _on_touch_screen_button_play_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME)

func _on_touch_screen_button_statistics_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.STATISTICS)

func _on_touch_screen_button_settings_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.SETTINGS)

func _on_touch_screen_button_quit_released() -> void:
	get_tree().quit()
