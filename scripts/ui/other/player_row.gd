class_name PlayerRow extends NinePatchRect
## Одна строка глобальной таблицы рекордов (отдельная сцена).
##
## Структура (слева направо):
##   Rank   — место игрока и двоеточие («99:»), фиксированная ширина;
##   Name   — компонент PlayerNickname (ник, растягивается);
##   Score  — счёт «current/best» через слэш, прижат вправо.
##
## Оформление по стилю игры:
##   - рамки: player_frame.png (обычные игроки, цвет текста 89cc89) и
##     current_player_frame.png (текущий игрок — вся строка белая ffffff);
##   - шрифт TerminalRogue-Regular, 16 px (задан в player_row.tscn).
##
## Строки создаются ТОЛЬКО из кода (StatisticsMenu), в редакторе их нет:
## MenuScreen собирает глитч-цели в _ready, поэтому строки не участвуют в
## glitch-переходах меню — они просто рисуются/стираются вместе со списком.

const FRAME_DEFAULT := preload("res://assets/sprites/ui/player_frame.png")
const FRAME_CURRENT := preload("res://assets/sprites/ui/current_player_frame.png")

## Цвета текста по контексту строки.
const COLOR_DEFAULT := Color(0.537255, 0.8, 0.537255)  # 89cc89
const COLOR_CURRENT := Color(1.0, 1.0, 1.0)            # ffffff

@onready var _rank: Label = $"Layout/Rank"
@onready var _name: PlayerNickname = $"Layout/Name"
@onready var _score: Label = $"Layout/Score"

## Заполнить строку данными игрока.
## rank_text — готовый текст места (например «-» для офлайн-строки);
## если пусто, место форматируется из rank как «N:».
func setup(rank: int, nickname: String, score_current: int,
                score_best: int, is_current: bool, rank_text := "") -> void:
        texture = FRAME_CURRENT if is_current else FRAME_DEFAULT
        var font_color := COLOR_CURRENT if is_current else COLOR_DEFAULT

        _rank.text = rank_text if not rank_text.is_empty() else "%d:" % rank
        _name.set_nickname(nickname)
        _score.text = "%d/%d" % [score_current, score_best]

        for label in [_rank, _name, _score]:
                label.add_theme_color_override("font_color", font_color)
