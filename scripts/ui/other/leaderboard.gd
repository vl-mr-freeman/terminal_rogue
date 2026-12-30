class_name Leaderboard extends ScrollContainer
## Таблица лидеров как самостоятельный узел. Инстансируется в статистике
## (по одному на режим в TabContainer, режим задаётся в редакторе через mode)
## и на экране смерти (один экземпляр с текущим режимом). Узел сам обновляет
## таблицу, когда становится видимым, и после финального коммита очков.
## Строки собираются из row_scene (player_row.tscn).

@export var mode: StringName = &"pve"
@export var row_scene: PackedScene

@onready var _rows: VBoxContainer = $"VBoxContainer (Rows)"

var _your_row: Control
var _generation := 0
var _screen: MenuScreen


func _ready() -> void:
		assert(row_scene != null, "Leaderboard: row_scene is not assigned in the editor")
		_screen = _menu_screen()
		visibility_changed.connect(_on_visibility_changed)
		RunSync.run_committed.connect(_on_run_committed)


func refresh() -> void:
		_generation += 1
		var generation := _generation
		_your_row = null
		_clear_rows()
		# Мгновенный ряд с локальным результатом (текущий до смерти / лучший):
		# если сервер ответит, строки будут перестроены по его данным.
		_add_row(0, LeaderboardClient.player_name, PlayerScore.current, RunSync.last_best, true, "-")
		_scroll_to_your_row()
		LeaderboardClient.fetch_leaderboard(
						mode, _on_loaded.bind(generation), _on_failed.bind(generation))


func _on_visibility_changed() -> void:
		if is_visible_in_tree():
				refresh()


func _on_run_committed(_current: int, _best: int) -> void:
		# Финальный коммит при смерти долетел до сервера - обновляем таблицу.
		if is_visible_in_tree():
				refresh()


func _on_loaded(entries: Array, you: Dictionary, generation: int) -> void:
		if generation != _generation:
				return
		_your_row = null
		_clear_rows()
		var you_in_list := false
		for entry in entries:
				var is_you: bool = str(entry.get("player_id", "")) == LeaderboardClient.player_id
				you_in_list = you_in_list or is_you
				_add_row(
								int(entry.get("rank", 0)),
								str(entry.get("name", "")),
								int(entry.get("score", 0)),
								int(entry.get("best", 0)),
								is_you
				)
		if not you.is_empty() and not you_in_list:
				_add_row(
								int(you.get("rank", 0)),
								str(you.get("name", "")),
								int(you.get("score", 0)),
								int(you.get("best", 0)),
								true
				)
		if entries.is_empty() and you.is_empty():
				_add_row(0, "NO DATA", 0, 0, false, "-")
		_scroll_to_your_row()


func _on_failed(_reason: String, generation: int) -> void:
		if generation != _generation:
				return
		_clear_rows()
		# Сервер недоступен: показываем локальные значения вместо пустой таблицы.
		_add_row(0, LeaderboardClient.player_name, PlayerScore.current, RunSync.last_best, true, "-")
		_scroll_to_your_row()


func _add_row(
		rank: int, nickname: String, score_current: int, score_best: int, is_current: bool, rank_text := ""
) -> void:
		var row := row_scene.instantiate() as Control
		_rows.add_child(row)
		var labels := row.get_node("MarginContainer/HBoxContainer") as HBoxContainer
		(labels.get_node("Label (Rank)") as Label).text = \
						rank_text if not rank_text.is_empty() else "%d:" % rank
		(labels.get_node("Label (Name)") as Label).text = nickname
		(labels.get_node("Label (Score)") as Label).text = "%d/%d" % [score_current, score_best]
		(row.get_node("Frame (Current)") as NinePatchRect).visible = is_current
		#if _screen != null:
		#		_screen.register_glitch_item(row)
		if is_current:
				_your_row = row


func _scroll_to_your_row() -> void:
		if _your_row == null or not is_instance_valid(_your_row):
				return
		await get_tree().process_frame
		if _your_row != null and is_instance_valid(_your_row):
				ensure_control_visible(_your_row)


func _clear_rows() -> void:
		for row in _rows.get_children():
				row.queue_free()


func _menu_screen() -> MenuScreen:
		var node: Node = self
		while node != null:
				node = node.get_parent()
				if node is MenuScreen:
						return node as MenuScreen
		return null
