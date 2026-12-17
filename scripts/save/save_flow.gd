class_name SaveFlow extends Node2D
## Единственный исполнитель сохранений. Никого не знает напрямую:
## состояние игры приходит событиями, результат уходит фактами.
##
## Потоки:
##   GameEvents.room_generated  → чекпоинт: сохранить текущее состояние
##   PlayerEvents.died          → SaveEvents.delete_requested
##   SaveEvents.save_requested  → SaveLoad.save() → SaveEvents.saved
##   SaveEvents.delete_requested→ SaveLoad.delete() → SaveEvents.deleted
##   SaveEvents.loaded          → излучается в _ready, слушает PlayerSpawner
##   SaveEvents.saved/deleted   → может слушать UI (иконка сохранения и т.п.)

var _health_current := 0.0
var _health_max := 0.0
var _protection_current := 0.0
var _protection_max := 0.0
var _weapon_paths: Array[String] = []
var _room_index := 0
var _has_player_state := false

func _enter_tree() -> void:
        GameEvents.room_generated.connect(_on_room_generated)
        SaveEvents.save_requested.connect(_on_save_requested)
        SaveEvents.delete_requested.connect(_on_delete_requested)
        PlayerEvents.health_changed.connect(_on_health_changed)
        PlayerEvents.protection_changed.connect(_on_protection_changed)
        PlayerEvents.weapons_changed.connect(_on_weapons_changed)
        PlayerEvents.died.connect(_on_player_died)

func _exit_tree() -> void:
        GameEvents.room_generated.disconnect(_on_room_generated)
        SaveEvents.save_requested.disconnect(_on_save_requested)
        SaveEvents.delete_requested.disconnect(_on_delete_requested)
        PlayerEvents.health_changed.disconnect(_on_health_changed)
        PlayerEvents.protection_changed.disconnect(_on_protection_changed)
        PlayerEvents.weapons_changed.disconnect(_on_weapons_changed)
        PlayerEvents.died.disconnect(_on_player_died)

func _ready() -> void:
        # Все подписчики уже в дереве (подписки в _enter_tree),
        # поэтому событие никто не пропустит.
        SaveEvents.loaded.emit(SaveLoad.load_data())

func _on_room_generated(room_index: int, _center_world: Vector2, _spawn_points: Array[Vector2]) -> void:
        _room_index = room_index
        if _has_player_state:
                SaveEvents.save_requested.emit()

func _on_health_changed(current: float, max: float) -> void:
        _health_current = current
        _health_max = max
        _has_player_state = true

func _on_protection_changed(current: float, max: float) -> void:
        _protection_current = current
        _protection_max = max
        _has_player_state = true

func _on_weapons_changed(scene_paths: Array[String]) -> void:
        _weapon_paths = scene_paths.duplicate()

func _on_player_died() -> void:
        SaveEvents.delete_requested.emit()

func _on_save_requested() -> void:
        var save_data := SaveData.new()
        save_data._room_count = _room_index
        save_data._player_health = _health_current
        save_data._player_health_max = _health_max
        save_data._player_protection = _protection_current
        save_data._player_protection_max = _protection_max
        save_data._weapons_scene_paths = _weapon_paths.duplicate()
        # Очки — часть чекпоинта: сохраняем то, что накопилось к новой комнате.
        save_data._score_current = PlayerScore.current
        save_data._score_best = PlayerScore.best
        SaveLoad.save(save_data)
        SaveEvents.saved.emit()

func _on_delete_requested() -> void:
        SaveLoad.delete()
        SaveEvents.deleted.emit()
