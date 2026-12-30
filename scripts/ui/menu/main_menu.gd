class_name MainMenu extends MenuScreen


func _on_button_play_pressed() -> void:
	# Запуск игры происходит по событию выбора режима. Сейчас режим один —
	# PvE, поэтому эмитим его сразу; позже между кнопкой и этим событием
	# встанет меню выбора режима (карточки), которое эмитит его же с
	# выбранным режимом — интеграция сведётся к новому экрану.
	GameEvents.emit_game_mode_selected(&"pve")


func _on_button_statistics_pressed() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.STATISTICS)


func _on_button_settings_pressed() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.SETTINGS)


func _on_button_quit_pressed() -> void:
	get_tree().quit()
