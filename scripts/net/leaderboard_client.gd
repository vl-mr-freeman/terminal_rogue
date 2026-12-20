extends Node

const TOP_LIMIT := 100

const SETTINGS_PATH := "user://leaderboard.cfg"
const IDENTITY_PATH := "user://player_identity.cfg"

#const DEFAULT_SERVER_URL := "http://127.0.0.1:8000"
const DEFAULT_SERVER_URL := "http://135.106.137.201:8000"

const DEFAULT_NAME := "Player"
const NAME_MAX_LENGTH := 16
const REQUEST_TIMEOUT := 6.0

signal leaderboard_loaded(entries: Array, you: Dictionary)
signal request_failed(reason: String)
signal submit_finished(ok: bool, rank: int)

signal name_pushed(ok: bool)

const NAME_PUSH_DEBOUNCE := 0.8

var server_url: String = DEFAULT_SERVER_URL

var player_id: String = ""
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

func set_player_name(value: String) -> void:
	player_name = value.strip_edges().substr(0, NAME_MAX_LENGTH)
	if player_name.is_empty():
		player_name = DEFAULT_NAME
		_store_identity()

		_name_push_timer.start()

func set_server_url(value: String) -> void:
	server_url = value.strip_edges()
	if server_url.is_empty():
		server_url = DEFAULT_SERVER_URL

	var cfg := ConfigFile.new()
	cfg.set_value("net", "server_url", server_url)
	cfg.save(SETTINGS_PATH)

func submit_score(score: int) -> void:
	var http := _make_request()
	var body := JSON.stringify({"player_id": player_id, "name": player_name, "score": score})
	var err := http.request(server_url + "/score", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		submit_finished.emit(false, 0)
		return

	http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, chunk: PackedByteArray):
		http.queue_free()
		_on_submit_response(code, chunk))

func push_name() -> void:
	var http := _make_request()
	var body := JSON.stringify({"player_id": player_id, "name": player_name})
	var err := http.request(server_url + "/name", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		name_pushed.emit(false)
		return

	http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, _chunk: PackedByteArray):
		http.queue_free()
		name_pushed.emit(code == 200))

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

func _on_save_checkpoint() -> void:
	submit_score(PlayerScore.current)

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
	leaderboard_loaded.emit((data as Dictionary).get("entries", []), you if you is Dictionary else {})

func _make_request() -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)
	return http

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


func _generate_default_name() -> String:
		return "%s%04d" % [DEFAULT_NAME, randi() % 10000]
