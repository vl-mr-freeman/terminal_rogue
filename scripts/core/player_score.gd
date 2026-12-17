extends Node
## Глобальный счёт очков игрока (autoload PlayerScore).
##
## Единственный владелец счёта. Источники очков НЕ знают про сейвы, UI и
## сеть: они излучают факты (GameEvents.enemy_killed и т.п.), а здесь счёт
## только растёт. Все остальные (SaveFlow, HUD, LeaderboardClient) слушают
## сигнал score_changed.
##
## Потоки:
##   GameEvents.enemy_killed → add(SCORE_PER_ENEMY)
##   SaveEvents.loaded       → восстановить current/best из сейва (или обнулить)
##   SaveEvents.deleted      → новый забег: current = 0, best НЕ трогаем
##   score_changed           → слушают SaveFlow (чекпоинт) и UI
##
## Лучший счёт переживает удаление сейва при смерти: он дублируется в
## user://score_best.cfg и восстанавливается при старте. Вдобавок сервер
## хранит best по device_id — это страховка от потери локальных файлов.

## Очки за одного убитого врага (примитивная схема).
const SCORE_PER_ENEMY := 10

## Отдельное хранилище лучшего счёта: умирает сейв — рекорд остаётся.
const BEST_STORE_PATH := "user://score_best.cfg"

signal score_changed(current: int, best: int)

var current := 0:
		set(value):
				current = value
				if current > best:
						best = current
				score_changed.emit(current, best)

var best := 0:
		set(value):
				var previous := best
				best = value
				if best > previous:
						_store_best()

func _enter_tree() -> void:
		GameEvents.enemy_killed.connect(add_for_enemy_kill)
		SaveEvents.loaded.connect(_on_save_loaded)
		SaveEvents.deleted.connect(reset_run)

func _ready() -> void:
		# Рекорд за всю историю живёт вне сейва — читаем его при старте.
		best = _load_best()

## Добавить очки (источники фактов вызывают это или add_for_enemy_kill).
func add(points: int) -> void:
		if points <= 0:
				return
		current += points

## Примитивная схема: +SCORE_PER_ENEMY за убитого врага.
func add_for_enemy_kill() -> void:
		add(SCORE_PER_ENEMY)

## Новый забег: текущий счёт обнуляется, рекорд остаётся.
func reset_run() -> void:
		current = 0

## Восстановление при загрузке сейва. save_data == null — чистый старт.
func _on_save_loaded(save_data: SaveData) -> void:
		if save_data == null:
				reset_run()
				return
		best = maxi(best, save_data._score_best)
		current = save_data._score_current

func _load_best() -> int:
		var cfg := ConfigFile.new()
		if cfg.load(BEST_STORE_PATH) == OK:
				return int(cfg.get_value("score", "best", 0))
		return 0

func _store_best() -> void:
		var cfg := ConfigFile.new()
		cfg.set_value("score", "best", best)
		cfg.save(BEST_STORE_PATH)
