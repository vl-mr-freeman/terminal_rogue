class_name PlayerRow extends NinePatchRect

@export var frame_default: Texture2D
@export var frame_current: Texture2D
const COLOR_DEFAULT := Color(0.537255, 0.8, 0.537255)
const COLOR_CURRENT := Color(1.0, 1.0, 1.0)
@onready var _rank: Label = $"Layout/Rank"
@onready var _name: PlayerNickname = $"Layout/Name"
@onready var _score: Label = $"Layout/Score"


func setup(
	rank: int, nickname: String, score_current: int, score_best: int, is_current: bool, rank_text := ""
) -> void:
	texture = frame_current if is_current else frame_default
	var font_color := COLOR_CURRENT if is_current else COLOR_DEFAULT
	_rank.text = rank_text if not rank_text.is_empty() else "%d:" % rank
	_name.nickname = nickname
	_score.text = "%d/%d" % [score_current, score_best]
	for label in [_rank, _name, _score]:
		label.add_theme_color_override("font_color", font_color)
