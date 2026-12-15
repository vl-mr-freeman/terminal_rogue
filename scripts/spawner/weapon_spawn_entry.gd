@tool
class_name WeaponSpawnEntry extends Resource

@export var scene: PackedScene
@export var base_weight: float = 1.0
@export var room_weight: CurveRange
@export var wave_weight: CurveRange

func _init() -> void:
	if room_weight == null:
		room_weight = CurveRange.new()
		room_weight.min_value = 1.0
		room_weight.max_value = 1.0
	if wave_weight == null:
		wave_weight = CurveRange.new()
		wave_weight.min_value = 1.0
		wave_weight.max_value = 1.0

func get_weight(room_count: float, wave_progress: float) -> float:
	var rw := room_weight.sample(room_count) if room_weight else 1.0
	var ww := wave_weight.sample(wave_progress) if wave_weight else 1.0
	return max(0.0, base_weight * rw * ww)
