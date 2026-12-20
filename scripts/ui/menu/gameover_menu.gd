class_name GameoverMenu extends MenuScreen
const AUTO_RESTART_DELAY := 5.0
@onready var _ads_progress_bar: TextureProgressBar = $"CanvasLayer/HBoxContainer/TextureProgressBar (Ads)"
@onready var _scroll: ScrollContainer = $"CanvasLayer/ScrollContainer"
@onready var _rows: VBoxContainer = $"CanvasLayer/ScrollContainer/Rows"

@export var row_scene: PackedScene

var _countdown := 0.0
var _your_row: Control

func _ready() -> void:
				super._ready()
				assert(row_scene != null, "GameoverMenu: row_scene is not assigned in the editor")
				LeaderboardClient.leaderboard_loaded.connect(_on_leaderboard_loaded)
				LeaderboardClient.request_failed.connect(_on_request_failed)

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
				LeaderboardClient.fetch_leaderboard()

func _on_hide_started() -> void:
				_countdown = 0.0
				_ads_progress_bar.value = AUTO_RESTART_DELAY

func _on_touch_screen_button_resume_released() -> void:
				_countdown = 0.0
				_ads_progress_bar.value = AUTO_RESTART_DELAY
				_restart_game()

func _on_touch_screen_button_ads_released() -> void:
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

func _on_request_failed(_reason: String) -> void:
				_clear_rows()
				_add_row(0, "OFFLINE", 0, 0, false, "-")
				_scroll_to_your_row()

func _add_row(rank: int, nickname: String, score_current: int, score_best: int,
								is_current: bool, rank_text := "") -> Control:
				var row := row_scene.instantiate() as Control
				_rows.add_child(row)
				row.setup(rank, nickname, score_current, score_best, is_current, rank_text)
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
