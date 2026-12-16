class_name PauseMenu extends MenuScreen

func _on_touch_screen_button_quit_released() -> void:
        # Плавный выход: menu_pause уходит в глитчи (set_target делает это
        # Menu), затем весь мир испаряется (TileMapGenerator), и только
        # после этого Menu перезагружает сцену.
        GameEvents.quit_requested.emit()

func _on_touch_screen_button_settings_released() -> void:
        MenuEvents.menu_requested.emit(MenuEvents.Type.SETTINGS, true)

func _on_touch_screen_button_resume_released() -> void:
        MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME, false)
