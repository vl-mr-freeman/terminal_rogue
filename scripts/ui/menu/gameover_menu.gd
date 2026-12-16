class_name GameoverMenu extends MenuScreen
## Экран Game Over. Автоперезапуск и полоска «рекламы» тикают по РЕАЛЬНОМУ
## времени: экран открывается при остановленном Engine.time_scale, поэтому
## Timer/Tween движка здесь не работают — считаем через RealTime.

const AUTO_RESTART_DELAY := 5.0

@onready var _ads_progress_bar: TextureProgressBar = $"CanvasLayer/HBoxContainer/TextureProgressBar (Ads)"

var _countdown := 0.0

func _process(_delta: float) -> void:
        if _countdown <= 0.0:
                return
        _countdown -= RealTime.delta(self)
        _ads_progress_bar.value = maxf(_countdown, 0.0)
        if _countdown <= 0.0:
                _restart_game()

func _on_show_started() -> void:
        _ads_progress_bar.max_value = AUTO_RESTART_DELAY
        _ads_progress_bar.value = AUTO_RESTART_DELAY
        _countdown = AUTO_RESTART_DELAY

func _on_hide_started() -> void:
        _countdown = 0.0
        _ads_progress_bar.value = AUTO_RESTART_DELAY

func _on_touch_screen_button_resume_pressed() -> void:
        pass

func _on_touch_screen_button_resume_released() -> void:
        _countdown = 0.0
        _ads_progress_bar.value = AUTO_RESTART_DELAY
        _restart_game()

func _on_touch_screen_button_ads_pressed() -> void:
        pass

func _on_touch_screen_button_ads_released() -> void:
        _countdown = 0.0
        _ads_progress_bar.value = AUTO_RESTART_DELAY
        # TODO: Play ad and restore game

func _on_timer_timeout() -> void:
        # Timer в сцене больше не используется (отсчёт идёт по реальному
        # времени в _process); метод оставлен под старое соединение сцены.
        pass

func _restart_game() -> void:
        _countdown = 0.0
        # НЕ мгновенная перезагрузка: menu_gameover и весь мир растворяются
        # в глитчах (тот же финал, что и при выходе из menu_pause), и только
        # после этого сцена спокойно перезагружается. Общая логика живёт в
        # Menu._fade_menus_and_evaporate.
        GameEvents.restart_requested.emit()
