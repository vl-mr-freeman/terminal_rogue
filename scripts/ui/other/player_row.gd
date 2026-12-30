class_name PlayerRow extends NinePatchRect

@export var frame_default: Texture2D
@export var frame_current: Texture2D

@onready var _rank: Label = $"MarginContainer/HBoxContainer/Label (Rank)"
@onready var _name: PlayerNickname = $"MarginContainer/HBoxContainer/Label (Name)"
@onready var _score: Label = $"MarginContainer/HBoxContainer/Label (Score)"


func setup(
	rank: int, nickname: String, score_current: int, score_best: int, is_current: bool, rank_text := ""
) -> void:
	texture = frame_current if is_current else frame_default
	_rank.text = rank_text if not rank_text.is_empty() else "%d:" % rank
	_name.nickname = nickname
	_score.text = "%d/%d" % [score_current, score_best]
