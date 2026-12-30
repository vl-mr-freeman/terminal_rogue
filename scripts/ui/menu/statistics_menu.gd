class_name StatisticsMenu extends MenuScreen
## Статистика по режимам: каждая вкладка TabContainer - instance сцены
## leaderboard.tscn со своим режимом (mode задаётся у инстанса в редакторе).
## Таблицы обновляют себя сами при появлении на экране и при переключении
## вкладок, скрипту меню остаётся только закрытие.

func _on_button_close_pressed() -> void:
        MenuEvents.emit_menu_back_requested()
