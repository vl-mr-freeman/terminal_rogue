class_name SaveData extends Resource

@export var _master_sound := 1.0
@export var _music_sound := 1.0
@export var _vfx_sound := 1.0
@export var _vibration := 1.0

@export var _room_count := 0
@export var _player_health := 250.0
@export var _player_health_max := 250.0
@export var _player_protection := 250.0
@export var _player_protection_max := 250.0
@export var _weapons_scene_paths: Array[String] = []

## Очки за текущий забег и лучший за всю историю (владелец — autoload PlayerScore).
## Чекпоинт делается при генерации каждой новой комнаты (см. SaveFlow).
@export var _score_current := 0
@export var _score_best := 0
