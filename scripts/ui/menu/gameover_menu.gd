class_name GameoverMenu extends MenuScreen
const AUTO_RESTART_DELAY := 5.0
@onready var _ads_progress_bar: TextureProgressBar = $"CanvasLayer/HBoxContainer/TextureProgressBar (Ads)"
@onready var _scroll: ScrollContainer = $"CanvasLayer/ScrollContainer"
@onready var _rows: VBoxContainer = $"CanvasLayer/ScrollContainer/Rows"

@export var row_scene: PackedScene
@export var scroll_track: Texture2D
@export var scroll_grabber: Texture2D

var _countdown := 0.0
var _your_row: Control
var _last_release_position := Vector2(INF, INF)

func _ready() -> void:
	super._ready()
	assert(row_scene != null, "GameoverMenu: row_scene is not assigned in the editor")
	assert(scroll_track != null, "GameoverMenu: scroll_track is not assigned in the editor")
	assert(scroll_grabber != null, "GameoverMenu: scroll_grabber is not assigned in the editor")
	var bar: ScrollBar = _scroll.get_v_scroll_bar()
	bar.use_parent_material = true
	var track_style = _make_track_style()
	var grabber_style = _make_grabber_style()
	bar.add_theme_stylebox_override("scroll", track_style)
	bar.add_theme_stylebox_override("scroll_focus", track_style)
	bar.add_theme_stylebox_override("grabber", grabber_style)
	bar.add_theme_stylebox_override("grabber_highlight", grabber_style)
	bar.add_theme_stylebox_override("grabber_pressed", grabber_style)
	LeaderboardClient.leaderboard_loaded.connect(_on_leaderboard_loaded)
	LeaderboardClient.request_failed.connect(_on_request_failed)
	RunSync.run_committed.connect(_on_run_committed)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_last_release_position = (event as InputEventScreenTouch).position
	elif event is InputEventMouse:
		_last_release_position = (event as InputEventMouse).position


func _is_release_inside_scroll() -> bool:
	if _last_release_position.x == INF:
		return false
	return _scroll.get_global_rect().has_point(_last_release_position)

func _process(_delta: float) -> void:
	if _countdown <= 0.0:
		return
	_countdown -= RealTime.delta(self)
	_ads_progress_bar.value = maxf(_countdown, 0.0)
	if _countdown <= 0.0:
		_restart_game()

func _on_show_started() -> void:
	_your_row = null
	_clear_rows()
	_countdown = AUTO_RESTART_DELAY
	_ads_progress_bar.value = _countdown
	# Мгновенный ряд с локальным результатом (текущий до смерти / лучший):
	# если сервер отвечает, ряды будут перестроены по данным с сервера.
	_add_row(0, LeaderboardClient.player_name, PlayerScore.current, RunSync.last_best, true, "-")
	_scroll_to_your_row()
	LeaderboardClient.fetch_leaderboard()

func _on_hide_started() -> void:
	_countdown = 0.0
	_ads_progress_bar.value = AUTO_RESTART_DELAY

func _on_touch_screen_button_resume_released() -> void:
	if _is_release_inside_scroll():
		return
	_countdown = 0.0
	_ads_progress_bar.value = AUTO_RESTART_DELAY
	_restart_game()

func _on_touch_screen_button_ads_released() -> void:
	if _is_release_inside_scroll():
		return
	_countdown = 0.0
	_ads_progress_bar.value = AUTO_RESTART_DELAY

func _on_leaderboard_loaded(entries: Array, you: Dictionary) -> void:
	_clear_rows()
	_your_row = null
	var you_in_list := false
	for entry in entries:
		var is_you: bool = str(entry.get("player_id", "")) == LeaderboardClient.player_id
		you_in_list = you_in_list or is_you
		_add_row(int(entry.get("rank", 0)), str(entry.get("name", "")),
				int(entry.get("score", 0)), int(entry.get("best", 0)), is_you)
	if not you.is_empty() and not you_in_list:
		_add_row(int(you.get("rank", 0)), str(you.get("name", "")),
				int(you.get("score", 0)), int(you.get("best", 0)), true)
	if entries.is_empty() and you.is_empty():
		_add_row(0, "NO DATA", 0, 0, false, "-")
	_scroll_to_your_row()

func _on_run_committed(_current: int, _best: int) -> void:
	if not is_visible_in_tree():
		return
	# Финальный коммит при смерти долетел до сервера - обновляем таблицу.
	LeaderboardClient.fetch_leaderboard()


func _on_request_failed(_reason: String) -> void:
	_clear_rows()
	# Сервер недоступен: показываем локальные значения (текущий до смерти
	# и лучший известный) вместо 0/0.
	_add_row(0, LeaderboardClient.player_name, PlayerScore.current, RunSync.last_best, true, "-")
	_scroll_to_your_row()

func _add_row(rank: int, nickname: String, score_current: int, score_best: int,
		is_current: bool, rank_text := "") -> Control:
	var row := row_scene.instantiate() as Control
	_rows.add_child(row)
	row.setup(rank, nickname, score_current, score_best, is_current, rank_text)
	register_glitch_item(row)
	if is_current:
		_your_row = row
	return row

func _scroll_to_your_row() -> void:
	if _your_row == null or not is_instance_valid(_your_row):
		return
	await get_tree().process_frame
	if _your_row != null and is_instance_valid(_your_row):
		_scroll.ensure_control_visible(_your_row)

func _clear_rows() -> void:
	for row in _rows.get_children():
		row.queue_free()

func _restart_game() -> void:
	_countdown = 0.0
	GameEvents.emit_restart_requested()

func _make_track_style() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = scroll_track
	style.texture_margin_left = 3.0
	style.texture_margin_right = 3.0
	style.texture_margin_top = 3.0
	style.texture_margin_bottom = 3.0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.content_margin_left = 6.0
	style.content_margin_right = 6.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	style.expand_margin_left = 0.0
	style.expand_margin_right = 0.0
	style.expand_margin_top = 0.0
	style.expand_margin_bottom = 0.0
	return style

func _make_grabber_style() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = scroll_grabber
	style.texture_margin_left = 1.0
	style.texture_margin_right = 1.0
	style.texture_margin_top = 1.0
	style.texture_margin_bottom = 1.0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.expand_margin_left = -1.0
	style.expand_margin_right = -1.0
	style.expand_margin_top = 0.0
	style.expand_margin_bottom = 0.0
	return style
