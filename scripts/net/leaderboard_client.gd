extends Node
## Сетевой клиент глобальной таблицы рекордов (autoload LeaderboardClient).
##
## Единственная точка выхода игры в интернет. Знает КТО игрок (device_id +
## ник) и КУДА слать (server_url), умеет ДВЕ вещи: отправить счёт и получить
## топ. Экран статистики слушает его сигналы и только рисует результат.
##
## Сервер (FastAPI + SQLite) лежит в server/ проекта: эндпоинты
## POST /score и GET /leaderboard. Адрес переопределяется через
## user://leaderboard.cfg (секция net, ключ server_url) — удобно для
## переключения между локальным сервером и продом без правки кода.
##
## Модель данных сервера: на каждого игрока хранится current_score
## (последний отправленный счёт забега) и best_score (рекорд за всё время).
## Таблица фильтруется/сортируется ТОЛЬКО по current, но в ответе приезжают
## ОБА показателя — строка в статистике рисует их через слэш.
##
## Потоки:
##   SaveEvents.saved (чекпоинт новой комнаты) → submit_score(PlayerScore.current)
##   PlayerEvents.died (финал забега)          → submit_score(PlayerScore.current)
##   StatisticsMenu                            → fetch_leaderboard()
##   leaderboard_loaded / request_failed       → экран рисует результат
##
## ВАЖНО про порядок подписок: этот autoload входит в дерево РАНЬШЕ сцены,
## поэтому его подписка на PlayerEvents.died срабатывает ДО того, как
## SaveFlow удалит сейв и PlayerScore обнулит current — финальный счёт
## забега успевает уйти на сервер. Не переносите эти строки в _ready
## наследников сцены.

## Сколько позиций запрашиваем у сервера. Экран показывает 7 строк
## одновременно, остальное доступно скроллом; игрок вне топ-100 всё равно
## видит свою строку внизу списка (сервер всегда возвращает его rank).
const TOP_LIMIT := 100

const SETTINGS_PATH := "user://leaderboard.cfg"
const IDENTITY_PATH := "user://player_identity.cfg"

## Адрес по умолчанию — локальный сервер из server/ (python main.py).
#const DEFAULT_SERVER_URL := "http://127.0.0.1:8000"
const DEFAULT_SERVER_URL := "http://135.106.137.201:8000"

## Префикс автогенерируемого ника: если игрок не менял имя, ему выдаётся
## «Player0137» (цифры случайные, уникальны в пределах устройства).
const DEFAULT_NAME := "Player"
const NAME_MAX_LENGTH := 16
const REQUEST_TIMEOUT := 6.0

## Топ загружен: entries — [{rank, player_id, name, score, best}, ...],
## you — {rank, name, score, best} или {} (игрока на сервере ещё нет).
signal leaderboard_loaded(entries: Array, you: Dictionary)
signal request_failed(reason: String)
signal submit_finished(ok: bool, rank: int)
## Ник долетел до сервера (ok=true) или нет. menu_settings может слушать,
## чтобы показать статус синхронизации.
signal name_pushed(ok: bool)

## Задержка перед отправкой ника на сервер: игрок печатает по буквам,
## поэтому каждый text_changed НЕ должен превращаться в HTTP-запрос —
## шлём последний вариант через паузу после последнего нажатия.
const NAME_PUSH_DEBOUNCE := 0.8

var server_url: String = DEFAULT_SERVER_URL
## Постоянный ключ игрока на сервере: генерируется один раз на устройство
## и НЕ меняется при смене ника — ник это просто удобное отображение.
var player_id: String = ""
## Отображаемое имя (меняется в menu_settings), хранится локально и на сервере.
var player_name: String = DEFAULT_NAME

var _crypto := Crypto.new()
var _name_push_timer := Timer.new()

func _enter_tree() -> void:
                _load_or_create_identity()
                _load_settings()

                SaveEvents.saved.connect(_on_save_checkpoint)
                PlayerEvents.died.connect(_on_player_died)

                _name_push_timer.wait_time = NAME_PUSH_DEBOUNCE
                _name_push_timer.one_shot = true
                _name_push_timer.timeout.connect(push_name)
                add_child(_name_push_timer)

## ── Публичный API ─────────────────────────────────────────────────────

## Сменить ник (вызывает menu_settings). Пустые строки заменяет DEFAULT_NAME.
## Локально сохраняется сразу, на сервер уходит с дебаунсом (см. push_name):
## menu_statistics рисует имена С СЕРВЕРА, поэтому без этой отправки
## таблица продолжала бы показывать старый ник до следующего чекпоинта.
func set_player_name(value: String) -> void:
                player_name = value.strip_edges().substr(0, NAME_MAX_LENGTH)
                if player_name.is_empty():
                                player_name = DEFAULT_NAME
                _store_identity()
                # Перезапускаем таймер: отправляем ПОСЛЕДНИЙ вариант ника,
                # когда игрок перестал печатать.
                _name_push_timer.start()

## Сменить адрес сервера и запомнить выбор.
func set_server_url(value: String) -> void:
                server_url = value.strip_edges()
                if server_url.is_empty():
                                server_url = DEFAULT_SERVER_URL
                var cfg := ConfigFile.new()
                cfg.set_value("net", "server_url", server_url)
                cfg.save(SETTINGS_PATH)

## Отправить счёт на сервер (сервер сам обновит current и best).
func submit_score(score: int) -> void:
                var http := _make_request()
                var body := JSON.stringify({"player_id": player_id, "name": player_name, "score": score})
                var err := http.request(server_url + "/score",
                                                ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
                if err != OK:
                                http.queue_free()
                                submit_finished.emit(false, 0)
                                return
                http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, chunk: PackedByteArray):
                                http.queue_free()
                                _on_submit_response(code, chunk))

## Отправить текущий ник на сервер (сервер обновит ТОЛЬКО имя, очки не
## трогает). Вызывается по таймеру-дебаунсу из set_player_name.
func push_name() -> void:
                var http := _make_request()
                var body := JSON.stringify({"player_id": player_id, "name": player_name})
                var err := http.request(server_url + "/name",
                                                ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
                if err != OK:
                                http.queue_free()
                                name_pushed.emit(false)
                                return
                http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, _chunk: PackedByteArray):
                                http.queue_free()
                                name_pushed.emit(code == 200))

## Запросить топ-TOP_LIMIT по ТЕКУЩЕМУ счёту (+ своё место и свои очки).
func fetch_leaderboard() -> void:
                var http := _make_request()
                var query := "/leaderboard?mode=current&limit=%d&player_id=%s" % [TOP_LIMIT, player_id]
                var err := http.request(server_url + query, [], HTTPClient.METHOD_GET)
                if err != OK:
                                http.queue_free()
                                request_failed.emit("request error %d" % err)
                                return
                http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, chunk: PackedByteArray):
                                http.queue_free()
                                _on_fetch_response(code, chunk))

## ── Внутреннее ────────────────────────────────────────────────────────

## Чекпоинт сейва — он же чекпоинт очков (новая комната → SaveFlow сохранил
## сейв → отправляем текущий счёт).
func _on_save_checkpoint() -> void:
                submit_score(PlayerScore.current)

## Финал забега: смерти → удаление сейва → обнуление current. Подписка из
## _enter_tree гарантирует, что мы читаем PlayerScore.current ДО обнуления.
func _on_player_died() -> void:
                submit_score(PlayerScore.current)

func _on_submit_response(code: int, chunk: PackedByteArray) -> void:
                var data: Variant = JSON.parse_string(chunk.get_string_from_utf8()) if code == 200 else null
                if data == null or not (data is Dictionary) or not bool((data as Dictionary).get("ok", false)):
                                submit_finished.emit(false, 0)
                                return
                submit_finished.emit(true, int((data as Dictionary).get("rank_current", 0)))

func _on_fetch_response(code: int, chunk: PackedByteArray) -> void:
                if code != 200:
                                request_failed.emit("HTTP %d" % code)
                                return
                var data: Variant = JSON.parse_string(chunk.get_string_from_utf8())
                if data == null or not (data is Dictionary) or not (data as Dictionary).has("entries"):
                                request_failed.emit("bad response")
                                return
                var you: Variant = (data as Dictionary).get("you")
                leaderboard_loaded.emit((data as Dictionary).get("entries", []),
                                                you if you is Dictionary else {})

func _make_request() -> HTTPRequest:
                var http := HTTPRequest.new()
                http.timeout = REQUEST_TIMEOUT
                add_child(http)
                return http

## device_id: один раз генерируется и живёт в user://player_identity.cfg
## вместе со стартовым ником PlayerXXXX (игрок может сменить его в настройках).
func _load_or_create_identity() -> void:
                var cfg := ConfigFile.new()
                if cfg.load(IDENTITY_PATH) == OK:
                                player_id = str(cfg.get_value("identity", "player_id", ""))
                                player_name = str(cfg.get_value("identity", "player_name", ""))
                if player_id.is_empty():
                                player_id = _generate_device_id()
                                player_name = _generate_default_name()
                                _store_identity()
                if player_name.is_empty():
                                player_name = _generate_default_name()
                                _store_identity()

func _store_identity() -> void:
                var cfg := ConfigFile.new()
                cfg.set_value("identity", "player_id", player_id)
                cfg.set_value("identity", "player_name", player_name)
                cfg.save(IDENTITY_PATH)

func _load_settings() -> void:
                var cfg := ConfigFile.new()
                if cfg.load(SETTINGS_PATH) == OK:
                                server_url = str(cfg.get_value("net", "server_url", DEFAULT_SERVER_URL))

func _generate_device_id() -> String:
                var hex := _crypto.generate_random_bytes(16).hex_encode()
                return "%s-%s-%s-%s-%s" % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4),
                                                hex.substr(16, 4), hex.substr(20, 12)]

## Дефолтный «сгенерированный» ник: Player + 4 случайные цифры.
func _generate_default_name() -> String:
                return "%s%04d" % [DEFAULT_NAME, randi() % 10000]
