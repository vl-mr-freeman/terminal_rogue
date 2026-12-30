extends Node

signal run_committed(current: int, best: int)

signal run_restore_finished(restored: bool)

const MAX_DELTAS := 256

# Последние известные значения счёта: last_current обновляется на каждом
# удачном коммите (в том числе на финальном при смерти), last_best - лучший
# результат с сервера. Используются экраном смерти, когда сервер недоступен.
var last_current := 0
var last_best := 0

var _pending_deltas: Array = []
var _in_flight_deltas: Array = []
var _last_known_score := 0
var _busy := false
var _debug_session := false
var _restore_consumed := false
var _commit_pending := false
var _dead := false
# Ран выполнен до конца (смерть): при старте следующей попытки сервер сначала
# сбрасывает текущий счёт (run/discard), и только потом запрашивается состояние.
var _discard_pending := false
var _run_active := false
var _generation := 0
var _syncing_score := false
var _cached_health := 0.0
var _cached_weapon_paths := PackedStringArray()
var _cached_passive_paths := PackedStringArray()
# Номер последней сгенерированной комнаты (как в room_generated) и номер
# комнаты, восстановленный с сервера: по нему TileMapGenerator продолжает
# нумерацию, чтобы TilemapEnemySpawner генерировал врагов нужной сложности.
var restored_room := 1
var _cached_room := 1
var current_mode := &"pve"


func _on_game_mode_selected(mode: StringName) -> void:
	current_mode = mode


func begin_debug_session() -> void:
	if _debug_session:
		return
	_debug_session = true
	_generation += 1
	_pending_deltas.clear()
	_in_flight_deltas.clear()
	_commit_pending = false
	_busy = false
	_dead = false


func _enter_tree() -> void:
	GameEvents.game_mode_selected.connect(_on_game_mode_selected)
	PlayerScore.score_changed.connect(_on_score_changed)
	PlayerEvents.health_changed.connect(_on_health_changed)
	PlayerEvents.inventory_reported.connect(_on_inventory_reported)
	GameEvents.room_generated.connect(_on_room_generated)
	GameEvents.room_cleared.connect(_on_room_cleared)
	GameEvents.world_evaporated.connect(_on_world_evaporated)
	PlayerEvents.died.connect(_on_player_died)


func _on_score_changed(current: int) -> void:
	if _debug_session:
		return
	if current == _last_known_score:
		return
	if _syncing_score:
		_last_known_score = current
		return
	if current > _last_known_score:
		_pending_deltas.append({"source": "kill", "amount": current - _last_known_score})
	_last_known_score = current


func _on_health_changed(current: float, _max_value: float) -> void:
	_cached_health = current


func _on_inventory_reported(
	weapon_paths: PackedStringArray, passive_scene_paths: PackedStringArray, _has_ability: bool
) -> void:
	_cached_weapon_paths = weapon_paths
	_cached_passive_paths = passive_scene_paths


func _on_room_generated(index: int, _center: Vector2, _points: Array[Vector2]) -> void:
	if _debug_session:
		return
	_cached_room = maxi(index, 0)
	if _run_active:
		return
	_run_active = true
	if _discard_pending:
		_discard_then_restore()
		return
	_fetch_run_state()


func _on_room_cleared() -> void:
	if _debug_session:
		return
	_commit_pending = true
	_try_send()


func _on_player_died() -> void:
	if _debug_session:
		return
	_dead = true
	# Не сбрасываем счёт сразу: сначала отправляем финальный коммит с
	# оставшимися дельтами, чтобы на экране смерти был виден текущий
	# (до смерти) результат и лучший. Сброс в 0 происходит при старте
	# следующей попытки (см. _discard_pending).
	_commit_pending = true
	_try_send()


func _on_world_evaporated() -> void:
	_generation += 1
	_run_active = false
	# Если прошлый ран завершился смертью - при генерации первой комнаты
	# новой попытки сервер сначала обнулит текущий счёт.
	if not _debug_session:
		_discard_pending = _discard_pending or _dead
	_debug_session = false
	_restore_consumed = false
	_cached_health = 0.0
	_cached_weapon_paths.clear()
	_cached_passive_paths.clear()
	_in_flight_deltas.clear()
	_dead = false
	_commit_pending = false
	_pending_deltas.clear()
	_last_known_score = 0
	_busy = false
	restored_room = 1
	_cached_room = 1


func _try_send() -> void:
	if _debug_session:
		return
	if _busy or _discard_pending:
		return
	if _dead:
		# Смерть: финальный коммит очков, чтобы на экране смерти
		# отображались текущий (до смерти) и лучший результаты.
		_send_commit()
		return
	if _commit_pending and not _pending_deltas.is_empty():
		_send_commit()


func _send_commit() -> void:
	if _pending_deltas.is_empty():
		return
	_commit_pending = false
	_in_flight_deltas = _pending_deltas.duplicate()
	_pending_deltas.clear()
	_consolidate(_in_flight_deltas)
	var payload := {
		"player_id": LeaderboardClient.player_id,
		"mode": String(current_mode),
		"deltas": _in_flight_deltas,
		"state":
		{
			"health": _cached_health,
			"weapons": Array(_cached_weapon_paths),
			"passives": Array(_cached_passive_paths),
			"passive": (_cached_passive_paths[0] if not _cached_passive_paths.is_empty() else ""),
			"room": _cached_room + 1,
		},
	}
	_busy = true
	var commit_body := JSON.stringify(payload)
	if not LeaderboardClient.request(
		"/run/commit", HTTPClient.METHOD_POST, commit_body, _on_commit_response.bind(_generation)
	):
		_pending_deltas = _in_flight_deltas + _pending_deltas
		_in_flight_deltas.clear()
		_commit_pending = true
		_busy = false
		_retry_send()


# Сброс счёта на сервере (ран умер) с последующим восстановлением состояния.
func _discard_then_restore() -> void:
	if _debug_session:
		return
	_busy = true
	var body := JSON.stringify({"player_id": LeaderboardClient.player_id, "mode": String(current_mode)})
	if not LeaderboardClient.request(
		"/run/discard", HTTPClient.METHOD_POST, body, _on_restart_discard_response.bind(_generation)
	):
		_busy = false
		_retry_discard()


func _consolidate(deltas: Array) -> void:
	if deltas.size() <= MAX_DELTAS:
		return
	var total := 0
	for delta in deltas:
		total += int(delta.get("amount", 0))
	deltas.clear()
	deltas.append({"source": "bulk", "amount": total})


func _retry_send() -> void:
	get_tree().create_timer(1.0).timeout.connect(_retry_if_current.bind(_generation))


func _retry_if_current(generation: int) -> void:
	if generation == _generation and not _debug_session:
		_try_send()


func _retry_discard() -> void:
	get_tree().create_timer(1.0).timeout.connect(_retry_discard_if_current.bind(_generation))


func _retry_discard_if_current(generation: int) -> void:
	if generation == _generation and not _debug_session and _discard_pending:
		_discard_then_restore()


func _on_commit_response(code: int, chunk: PackedByteArray, generation: int) -> void:
	if generation != _generation or _debug_session:
		return
	_busy = false
	if code == 200:
		var data: Variant = JSON.parse_string(chunk.get_string_from_utf8())
		if data is Dictionary and bool((data as Dictionary).get("ok", false)):
			last_current = int((data as Dictionary).get("current", 0))
			last_best = int((data as Dictionary).get("best", 0))
			run_committed.emit(last_current, last_best)
			_in_flight_deltas.clear()
			if _dead or _commit_pending:
				_try_send()
			return
	_pending_deltas = _in_flight_deltas + _pending_deltas
	_in_flight_deltas.clear()
	_commit_pending = true
	_retry_send()


func _on_restart_discard_response(code: int, _chunk: PackedByteArray, generation: int) -> void:
	if generation != _generation or _debug_session:
		return
	_busy = false
	if code != 200:
		_retry_discard()
		return
	_discard_pending = false
	_fetch_run_state()


func _fetch_run_state() -> void:
	if _debug_session:
		return
	var generation := _generation
	var query := "/run/state?player_id=%s&mode=%s" % [
		LeaderboardClient.player_id,
		String(current_mode),
	]
	if not LeaderboardClient.request(query, HTTPClient.METHOD_GET, "", _on_state_response.bind(generation)):
		run_restore_finished.emit(false)


func _on_state_response(code: int, chunk: PackedByteArray, generation: int) -> void:
	if generation != _generation or _debug_session or _dead or _restore_consumed:
		return
	if code != 200:
		run_restore_finished.emit(false)
		return
	var data: Variant = JSON.parse_string(chunk.get_string_from_utf8())
	if not (data is Dictionary) or not bool((data as Dictionary).get("ok", false)):
		run_restore_finished.emit(false)
		return
	_restore_consumed = true
	var state: Dictionary = data as Dictionary
	restored_room = maxi(int(state.get("room", 1)), 1)
	_syncing_score = true
	PlayerScore.current = maxi(int(state.get("score", 0)), 0)
	_syncing_score = false
	var weapons := PackedStringArray()
	var raw_weapons: Variant = state.get("weapons", [])
	if raw_weapons is Array:
		for path in raw_weapons as Array:
			weapons.append(str(path))
	var health := float(state.get("health", 0.0))
	var passive_paths := PackedStringArray()
	var raw_passives: Variant = state.get("passives", null)
	if raw_passives is Array:
		for path in raw_passives as Array:
			var passive_path := str(path)
			if not passive_path.is_empty():
				passive_paths.append(passive_path)
	var legacy_passive := str(state.get("passive", ""))
	if passive_paths.is_empty() and not legacy_passive.is_empty():
		passive_paths.append(legacy_passive)
	if health > 0.0:
		PlayerEvents.emit_run_restored(health, weapons, passive_paths)
	run_restore_finished.emit(true)
