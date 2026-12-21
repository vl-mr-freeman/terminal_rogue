extends Node

const TOP_LIMIT := 100
const IDENTITY_PATH := "user://player_identity.cfg"
const DEFAULT_SERVER_URL := "http://135.106.137.201:8000"
const REQUEST_SECRET := "tr-sgn-9f2b7c4e1a8d5f60b3e7c1d2a4f6e8b0"
const DEFAULT_NAME := "Player"
const NAME_MAX_LENGTH := 16
const REQUEST_TIMEOUT := 6.0
const NAME_PUSH_DEBOUNCE := 0.8

signal leaderboard_loaded(entries: Array, you: Dictionary)

signal request_failed(reason: String)

signal name_pushed(ok: bool)

signal name_received(name: String)

var server_url: String = DEFAULT_SERVER_URL
var player_id: String = ""
var player_name: String:
        get:
                return _player_name
        set(value):
                var cleaned := value.strip_edges().substr(0, NAME_MAX_LENGTH)
                _player_name = cleaned if not cleaned.is_empty() else DEFAULT_NAME
                _store_identity()
                _name_push_timer.start()
var _player_name := ""
var _crypto := Crypto.new()
var _secret_bytes := REQUEST_SECRET.to_utf8_buffer()
var _name_push_timer := Timer.new()


func _enter_tree() -> void:
        _load_or_create_identity()
        _name_push_timer.wait_time = NAME_PUSH_DEBOUNCE
        _name_push_timer.one_shot = true
        _name_push_timer.timeout.connect(push_name)
        add_child(_name_push_timer)
        fetch_profile()


func push_name() -> void:
        var body := JSON.stringify({"player_id": player_id, "name": player_name})
        if not _send("/name", HTTPClient.METHOD_POST, body, _on_name_push_response):
                name_pushed.emit(false)


func _on_name_push_response(code: int, _chunk: PackedByteArray) -> void:
        name_pushed.emit(code == 200)


func fetch_profile() -> void:
        if not _send("/player?player_id=%s" % player_id, HTTPClient.METHOD_GET, "", _on_profile_response):
                request_failed.emit("request error")


func _on_profile_response(code: int, chunk: PackedByteArray) -> void:
        if code == 404:
                push_name()
                return
        if code != 200:
                request_failed.emit("HTTP %d" % code)
                return
        var data: Variant = JSON.parse_string(chunk.get_string_from_utf8())
        if data is Dictionary:
                var name := str((data as Dictionary).get("name", ""))
                if not name.is_empty():
                        _player_name = name
                        name_received.emit(player_name)


func fetch_leaderboard() -> void:
        var query := "/leaderboard?mode=current&limit=%d&player_id=%s" % [TOP_LIMIT, player_id]
        if not _send(query, HTTPClient.METHOD_GET, "", _on_fetch_response):
                request_failed.emit("request error")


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


func request(path: String, method: int, body: String, on_completed: Callable) -> bool:
        return _send(path, method, body, on_completed)


func _send(path: String, method: int, body: String, on_completed: Callable) -> bool:
        var http := _make_request()
        var timestamp := int(Time.get_unix_time_from_system())
        var headers := PackedStringArray(
                [
                        "Content-Type: application/json",
                        "X-Timestamp: %d" % timestamp,
                        "X-Signature: %s" % _sign(timestamp, body),
                ]
        )
        if http.request(server_url + path, headers, method, body) != OK:
                http.queue_free()
                return false
        http.request_completed.connect(
                func(_result: int, code: int, _headers: PackedStringArray, chunk: PackedByteArray):
                        http.queue_free()
                        on_completed.call(code, chunk)
        )
        return true


func _sign(timestamp: int, body: String) -> String:
        var context := HMACContext.new()
        context.start(HashingContext.HASH_SHA256, _secret_bytes)
        context.update(("%d:%s" % [timestamp, body]).to_utf8_buffer())
        return context.finish().hex_encode()


func _make_request() -> HTTPRequest:
        var http := HTTPRequest.new()
        http.timeout = REQUEST_TIMEOUT
        add_child(http)
        return http


func _load_or_create_identity() -> void:
        var cfg := ConfigFile.new()
        if cfg.load(IDENTITY_PATH) == OK:
                player_id = str(cfg.get_value("identity", "player_id", ""))
                _player_name = str(cfg.get_value("identity", "player_name", ""))
        if player_id.is_empty():
                player_id = _generate_device_id()
        if _player_name.is_empty():
                _player_name = _generate_default_name()
        _store_identity()
        push_name()


func _store_identity() -> void:
        var cfg := ConfigFile.new()
        cfg.set_value("identity", "player_id", player_id)
        cfg.set_value("identity", "player_name", _player_name)
        cfg.save(IDENTITY_PATH)


func _generate_device_id() -> String:
        var hex := _crypto.generate_random_bytes(16).hex_encode()
        return (
                "%s-%s-%s-%s-%s"
                % [hex.substr(0, 8), hex.substr(8, 4), hex.substr(12, 4), hex.substr(16, 4), hex.substr(20, 12)]
        )


func _generate_default_name() -> String:
        return "%s%04d" % [DEFAULT_NAME, randi() % 10000]
