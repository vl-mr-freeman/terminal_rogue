class_name TilemapEnemySpawner extends TilemapSceneSpawner

signal wave_started(wave_index: int, total_waves: int)
signal wave_complete(wave_index: int, total_waves: int)
signal room_cleared()

@export_group("Per Room")
@export var waves_per_room: CurveRange
@export var enemies_per_room: CurveRange

@export_group("Per Wave")
@export var enemies_per_wave: CurveRange

@export_group("Timing")
@export var wave_delay_per_room: CurveRange
@export var spawn_delay_per_wave: CurveRange

@export_group("Entries")
@export var entries: Array[EnemySpawnEntry] = []

var _room_count: int = 0
var _total_waves: int = 0
var _total_enemies: int = 0
var _current_wave: int = 0
var _wave_enemy_counts: Array[int] = []
var _spawned_in_wave: int = 0
var _spawning_complete: bool = false
var _alive_enemies: int = 0
var _in_battle := false

## Точки спавна текущей комнаты (приходят с GameEvents.room_generated).
var _spawn_points: Array[Vector2] = []
var _room_center: Vector2 = Vector2.ZERO
const MIN_PLAYER_DISTANCE := 160.0

var _spawn_timer: Timer
var _wave_timer: Timer

## Геймплей заблокирован (открыт menu_main): бой ждёт нажатия Play.
## По умолчанию true — страховка, если сигнал gameplay_locked пришёл
## раньше подключения к шине.
var _locked := true
## Комната, ожидающая разблокировки геймплея (первая при старте).
var _pending_room := false
var _pending_room_index := 0
var _pending_points: Array[Vector2] = []
var _pending_center := Vector2.ZERO

func _ready() -> void:
		_spawn_timer = Timer.new()
		_spawn_timer.one_shot = true
		_spawn_timer.timeout.connect(_on_spawn_timer_timeout)
		add_child(_spawn_timer)

		_wave_timer = Timer.new()
		_wave_timer.one_shot = true
		_wave_timer.timeout.connect(_on_wave_timer_timeout)
		add_child(_wave_timer)

func _enter_tree() -> void:
		GameEvents.room_generated.connect(_on_room_generated)
		GameEvents.gameplay_locked.connect(_on_gameplay_locked)
		GameEvents.gameplay_unlocked.connect(_on_gameplay_unlocked)

func _exit_tree() -> void:
		GameEvents.room_generated.disconnect(_on_room_generated)
		GameEvents.gameplay_locked.disconnect(_on_gameplay_locked)
		GameEvents.gameplay_unlocked.disconnect(_on_gameplay_unlocked)

func _on_gameplay_locked() -> void:
		_locked = true

func _on_gameplay_unlocked() -> void:
		_locked = false
		# Если первая комната успела проявиться при открытом menu_main —
		# сразу начинаем в ней бой.
		if _pending_room:
				_pending_room = false
				start_room(_pending_room_index, _pending_points, _pending_center)

## Комната проявилась из глитчей — начинаем бой в ней.
## При заблокированном геймплее (menu_main ещё открыт) бой ставится на
## ожидание и стартует по gameplay_unlocked.
func _on_room_generated(room_index: int, center_world: Vector2, spawn_points: Array[Vector2]) -> void:
		_in_battle = false
		if _locked:
				_pending_room = true
				_pending_room_index = room_index
				_pending_points = spawn_points.duplicate()
				_pending_center = center_world
				return
		start_room(room_index, spawn_points.duplicate(), center_world)

func start_room(room_count: int, spawn_points: Array[Vector2] = [], room_center: Vector2 = Vector2.ZERO) -> void:
		if not is_active:
				return
		_in_battle = true
		_room_count = room_count
		_spawn_points = spawn_points
		_room_center = room_center

		_total_waves = max(0, waves_per_room.sample_int(float(_room_count)) if waves_per_room else 3)
		_total_enemies = max(0, enemies_per_room.sample_int(float(_room_count)) if enemies_per_room else 10)

		_wave_enemy_counts = _distribute_enemies(_total_enemies, _total_waves)

		_current_wave = 0
		_spawning_complete = false
		_alive_enemies = 0

		if _total_waves <= 0 or _total_enemies <= 0:
				_spawning_complete = true
				_check_room_cleared()
				return

		_start_wave()

func _distribute_enemies(total: int, waves: int) -> Array[int]:
		if waves <= 0:
				return []
		if total <= 0:
				var zeros: Array[int] = []
				for i in range(waves):
						zeros.append(0)
				return zeros

		var weights: Array[float] = []
		var sum := 0.0
		for i in range(waves):
				var x := float(i) / float(max(1, waves - 1))
				var w : float = max(0.0, enemies_per_wave.sample(x) if enemies_per_wave else 1.0)
				weights.append(w)
				sum += w

		if sum <= 0.0:
				var per := total / waves
				var result: Array[int] = []
				var used := 0
				for i in range(waves - 1):
						result.append(per)
						used += per
				result.append(total - used)
				return result

		var counts: Array[int] = []
		var assigned := 0
		for i in range(waves - 1):
				var c : float = max(0, roundi(total * weights[i] / sum))
				counts.append(c)
				assigned += c
		counts.append(max(0, total - assigned))
		return counts

func _start_wave() -> void:
		_current_wave += 1
		_spawned_in_wave = 0
		wave_started.emit(_current_wave, _total_waves)

		var wp := float(_current_wave - 1) / float(max(1, _total_waves - 1))
		var delay : float = max(0.0, wave_delay_per_room.sample(wp) if wave_delay_per_room else 1.0)
		_wave_timer.start(delay)

func _on_wave_timer_timeout() -> void:
		var wave_total: int = _wave_enemy_counts[_current_wave - 1]
		if wave_total <= 0:
				_finish_wave()
				return

		_spawn_enemy_in_wave()
		_spawned_in_wave = 1

		if _spawned_in_wave < wave_total:
				_spawn_timer.start(_get_spawn_delay_per_wave(_spawned_in_wave - 1, wave_total))
		else:
				_finish_wave()

func _on_spawn_timer_timeout() -> void:
		_spawn_enemy_in_wave()
		_spawned_in_wave += 1

		var wave_total: int = _wave_enemy_counts[_current_wave - 1]
		if _spawned_in_wave < wave_total:
				_spawn_timer.start(_get_spawn_delay_per_wave(_spawned_in_wave - 1, wave_total))
		else:
				_finish_wave()

func _get_spawn_delay_per_wave(index: int, total: int) -> float:
		var wp := float(index) / float(max(1, total - 1))
		return max(0.0, spawn_delay_per_wave.sample(wp) if spawn_delay_per_wave else 0.5)

func _finish_wave() -> void:
		wave_complete.emit(_current_wave, _total_waves)
		if _current_wave < _total_waves:
				_start_wave()
		else:
				_spawning_complete = true
				_check_room_cleared()

func _spawn_enemy_in_wave() -> void:
		if entries.is_empty():
				return

		var wave_progress := float(_current_wave - 1) / float(max(1, _total_waves - 1))
		var entry: EnemySpawnEntry = _pick_weighted(entries, float(_room_count), wave_progress)
		if entry == null or entry.scene == null:
				return

		var enemy_node := _spawn_in_room(entry.scene)
		if enemy_node == null:
				return

		var enemy := enemy_node# as Actor
		if enemy == null:
				return

		_alive_enemies += 1
		enemy.tree_exited.connect(_on_enemy_removed)

		var equipment : ActorEquipment = enemy.get_node("ActorEquipment") as ActorEquipment
		if equipment:
				var weapon_entry: WeaponSpawnEntry = entry.pick_weapon(float(_room_count), wave_progress)
				if weapon_entry and weapon_entry.scene:
						var weapon := weapon_entry.scene.instantiate()
						get_tree().current_scene.add_child(weapon)
						equipment.pickup_weapon(weapon)

## Спавн в точке комнаты: подальше от центра (игрока), с небольшим джиттером.
func _spawn_in_room(scene: PackedScene) -> Node2D:
		if not is_active or not scene:
				return null
		var instance := scene.instantiate() as Node2D
		if instance == null:
				return null
		get_tree().current_scene.add_child(instance)
		instance.global_position = _pick_spawn_position()
		return instance

func _pick_spawn_position() -> Vector2:
		var points := _spawn_points
		if points.is_empty():
				return get_random_spawn_position()

		var best: Vector2 = points[randi() % points.size()]
		# Несколько попыток взять точку подальше от центра комнаты.
		for _i in 5:
				var candidate: Vector2 = points[randi() % points.size()]
				if candidate.distance_to(_room_center) > MIN_PLAYER_DISTANCE:
						best = candidate
						break
		return best + Vector2(randf_range(-20, 20), randf_range(-20, 20))

func _pick_weighted(entries: Array[EnemySpawnEntry], room_count: float, wave_progress: float) -> EnemySpawnEntry:
		var total_w := 0.0
		var weights: Array[float] = []

		for e in entries:
				var w := e.get_weight(room_count, wave_progress)
				weights.append(w)
				total_w += w

		if total_w <= 0.0:
				if entries.is_empty():
						return null
				return entries[randi() % entries.size()]

		var r := randf() * total_w
		var acc := 0.0
		for i in range(entries.size()):
				acc += weights[i]
				if r <= acc:
						return entries[i]

		return entries.back() if not entries.is_empty() else null

func _on_enemy_removed() -> void:
		_alive_enemies = max(0, _alive_enemies - 1)
		_check_room_cleared()

func _check_room_cleared() -> void:
		if _spawning_complete and _alive_enemies <= 0:
				_in_battle = false
				room_cleared.emit()
				GameEvents.room_cleared.emit()
