class_name StatisticsMenu extends MenuScreen

@export var row_scene: PackedScene
@export var scroll_track: Texture2D
@export var scroll_grabber: Texture2D
@onready var _scroll: ScrollContainer = $"CanvasLayer/ScrollContainer"
@onready var _rows: VBoxContainer = $"CanvasLayer/ScrollContainer/Rows"


func _ready() -> void:
	super._ready()
	assert(row_scene != null, "StatisticsMenu: row_scene is not assigned in the editor")
	assert(scroll_track != null, "StatisticsMenu: scroll_track is not assigned in the editor")
	assert(scroll_grabber != null, "StatisticsMenu: scroll_grabber is not assigned in the editor")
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


func _on_show_started() -> void:
	_clear_rows()
	LeaderboardClient.fetch_leaderboard()


func _on_hide_finished() -> void:
	_clear_rows()


func _on_leaderboard_loaded(entries: Array, you: Dictionary) -> void:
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


func _on_request_failed(_reason: String) -> void:
	_clear_rows()
	_add_row(0, "OFFLINE", 0, 0, false, "-")


func _add_row(
	rank: int, nickname: String, score_current: int, score_best: int, is_current: bool, rank_text := ""
) -> void:
	var row := row_scene.instantiate()
	_rows.add_child(row)
	row.setup(rank, nickname, score_current, score_best, is_current, rank_text)
	register_glitch_item(row)


func _clear_rows() -> void:
	for row in _rows.get_children():
		row.queue_free()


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
