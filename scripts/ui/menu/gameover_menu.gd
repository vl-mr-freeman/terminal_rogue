class_name GameoverMenu extends MenuScreen
## Экран смерти: таблица лидеров - instance сцены leaderboard.tscn (текущий
## режим), она сама показывает локальный результат и обновляется с сервера.
## Меню управляет только автоперезапуском и кнопкой рекламы.

const AUTO_RESTART_DELAY := 5.0

@onready var _ads_progress_bar: TextureProgressBar = $"PanelContainer/MarginContainer/VBoxContainer/Button (Ad)/TextureProgressBar (Ad)"
@onready var _leaderboard: Leaderboard = $"PanelContainer/MarginContainer/VBoxContainer/Leaderboard"

var _countdown := 0.0
var _last_release_position := Vector2(INF, INF)


func _ready() -> void:
		super._ready()


func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
				_last_release_position = (event as InputEventScreenTouch).position
		elif event is InputEventMouse:
				_last_release_position = (event as InputEventMouse).position


func _is_release_inside_scroll() -> bool:
		if _last_release_position.x == INF:
				return false
		return _leaderboard.get_global_rect().has_point(_last_release_position)


func _process(_delta: float) -> void:
		if _countdown <= 0.0:
				return
		_countdown -= RealTime.delta(self)
		# Заливка pressed-стилем растёт по мере приближения автоперезапуска.
		_ads_progress_bar.value = AUTO_RESTART_DELAY - maxf(_countdown, 0.0)
		if _countdown <= 0.0:
				_restart_game()


func _on_show_started() -> void:
		_countdown = AUTO_RESTART_DELAY
		_ads_progress_bar.value = 0.0


func _on_hide_started() -> void:
		_countdown = 0.0
		_ads_progress_bar.value = 0.0


func _restart_game() -> void:
		_countdown = 0.0
		GameEvents.emit_restart_requested()


func _on_button_close_pressed() -> void:
		if _is_release_inside_scroll():
				return
		_restart_game()


func _on_button_ad_pressed() -> void:
		if _is_release_inside_scroll():
				return
		# Заглушка просмотра рекламы: после нажатия продолжаем (рестарт).
		_restart_game()
