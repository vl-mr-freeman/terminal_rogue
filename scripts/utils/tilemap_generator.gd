class_name TileMapGenerator extends Node2D

# ════════════════════════════════════════════════════════════════════
#  НАПРАВЛЕНИЯ
#  Привязаны к grid_to_isometric (Stacked Offset). Если на экране
#  окажется повёрнуто не так, поменяй векторы в DIR_VECTORS.
#    North = вверх-влево, East = вверх-вправо,
#    South = вниз-вправо, West  = вниз-влево
# ════════════════════════════════════════════════════════════════════
const DIR_N := 1
const DIR_E := 2
const DIR_S := 4
const DIR_W := 8
const DIR_BITS := [DIR_N, DIR_E, DIR_S, DIR_W]
const DIR_VECTORS := {
		DIR_N: Vector2i(0, -1),
		DIR_E: Vector2i(-1, 0),
		DIR_S: Vector2i(0, 1),
		DIR_W: Vector2i(1, 0),
}
const GRID_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

const NO_DOOR := Vector2i(2147483647, 2147483647)
const MAX_NARROW_GAP := 2      # щели пола уже этого значения закрашиваются
const ROOM_CLEARANCE := 3      # минимальное расстояние между полами разных комнат

# Фигуры препятствий: "#" = клетка препятствия. Добавляй свои.
const SHAPES := {
		"dot":    ["#"],
		"I":      ["####"],
		"I3":     ["###"],
		"L":      ["###", "#..", "#.."],   # «Г»
		"U":      ["###", "#.#"],          # «П»
		"T":      ["###", ".#.", ".#."],
		"plus":   [".#.", "###", ".#."],
		"square": ["##", "##"],
		"Z":      ["##.", ".##"],
}

# ════════════════════════════════════════════════════════════════════
#  НАСТРОЙКИ
# ════════════════════════════════════════════════════════════════════
@export_group("Layers")
@export var floor_layer: TileMapLayer
@export var wall_layer: TileMapLayer
## Низкие препятствия (пули пролетают, физика настраивается в TileSet).
@export var obstacle_low_layer: TileMapLayer
## Высокие препятствия (блокируют пули).
@export var obstacle_high_layer: TileMapLayer
## Отдельный слой для trigger и terminal (сцены-тайлы).
@export var interactive_layer: TileMapLayer

@export_group("Tiles")
## Пол. Выбор по weight.
@export var floor_tiles: Array[TileVariant] = []
## Колонны (углы, торцы, стыки).
## directions = С КАКИХ СТОРОН к колонне подходит стена (соседние стены).
## Угол из двух сторон = два флага. Пусто = ALL (запасной вариант).
@export var wall_pillars: Array[TileVariant] = []
## Прямые участки стены между колоннами.
## directions = в какую сторону СМОТРИТ стена, то есть где комната.
## North+South на одном тайле допустимо.
@export var wall_segments: Array[TileVariant] = []
## Препятствия. directions = с каких сторон фигура продолжается (соседи той же фигуры).
## Пусто = ALL. Так можно делать торцы, например.
@export var obstacles_low: Array[TileVariant] = []
@export var obstacles_high: Array[TileVariant] = []

@export_group("Interactive")
## Сцена-тайл зоны боя (рисуется 3x3 в центре комнаты).
## Для Scenes Collection: source_id = ID источника, atlas_coords = (0,0),
## alternative_tile = ID сцены внутри источника.
@export var trigger_tile: TileVariant
## Сцена-тайл зоны выхода (рисуется 3x3 у входа в комнату при room_cleared).
@export var exit_trigger_tile: TileVariant
## Сцена-тайл терминала (рисуется одним тайлом в центре).
@export var terminal_tile: TileVariant
## Автоматически ставить триггер при генерации комнаты.
## Выключи, если хочешь вызывать generate_trigger() сам.
@export var auto_trigger := true

@export_group("Corridor")
@export_range(1, 9, 2) var corridor_width := 3
## Длина коридора (расстояние между комнатами) в клетках.
@export var room_spacing_range := Vector2i(4, 8)

@export_group("Room body")
@export var body_width_range := Vector2i(12, 16)
@export var body_height_range := Vector2i(12, 16)

@export_group("Alcoves")
@export var alcove_count_range := Vector2i(1, 3)
## Длина закутка вдоль стены (лучше не меньше corridor_width + 1).
@export var alcove_length_range := Vector2i(4, 7)
## Насколько закуток выступает наружу.
@export var alcove_depth_range := Vector2i(3, 5)

@export_group("Holes")
@export var hole_count_range := Vector2i(0, 2)
@export var hole_size_range := Vector2i(2, 4)
## Минимальное расстояние от дыры до края комнаты и до других дыр.
@export var hole_margin := 3

@export_group("Obstacles")
## Сколько фигур высоких препятствий ставить (расставляются первыми).
@export var obstacle_high_count_range := Vector2i(1, 3)
## Сколько фигур низких препятствий ставить (обходят высокие и друг друга).
@export var obstacle_low_count_range := Vector2i(2, 4)
@export var obstacle_shapes: Array[String] = ["dot", "I", "I3", "L", "U", "T", "plus", "square", "Z"]
## Свободных клеток между препятствием и стеной/дырой.
@export var obstacle_wall_margin := 2
## Свободных клеток между разными препятствиями (общее для low и high).
@export var obstacle_spacing := 2
## Радиус свободной зоны вокруг центра (триггер/терминал/спавн игрока).
## Не ставь меньше 1, иначе 3x3 не поместится.
@export var center_clear_radius := 3
## Глубина свободной зоны перед дверью.
@export var door_clear_depth := 4

@export_group("Misc")
@export var spawn_point_count := 10
@export var max_attempts := 30
## 0 = случайный сид.
@export var random_seed := 0
## Сгенерировать первую комнату в _ready (первая комната всегда без terminal).
@export var auto_generate_first := true


# ════════════════════════════════════════════════════════════════════
#  ДАННЫЕ
# ════════════════════════════════════════════════════════════════════
class GeneratedRoom extends RefCounted:
		var id := 0
		var cells := {}              # Vector2i -> true, пол комнаты
		var obstacles := {}          # Vector2i -> true, ВСЕ препятствия (low + high)
		var corridor := {}           # Vector2i -> true, коридор, ведущий В эту комнату
		var body := Rect2i()
		var center := Vector2i.ZERO  # клетка (для триггера)
		var entrance := Vector2i.ZERO   # клетка двери, через которую вошли
		var trigger_cells: Array[Vector2i] = []   # клетки, занятые зоной trigger
		# То, что нужно игре (глобальные координаты):
		var center_world := Vector2.ZERO
		var entrance_world := Vector2.ZERO
		var spawn_points: Array[Vector2] = []

var _rooms: Array[GeneratedRoom] = []
var _floor := {}   # Vector2i -> true. Пол всех комнат и коридоров.
var _next_id := 0
var _last_dir := Vector2i.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
		if random_seed == 0:
				_rng.randomize()
		else:
				_rng.seed = random_seed
		_validate_setup()

		if auto_generate_first:
				generate_next_room()
func _enter_tree() -> void:
	GameEvents.next_room_requested.connect(_on_next_room_requested)
	GameEvents.room_cleared.connect(_on_room_cleared)


func _exit_tree() -> void:
	GameEvents.next_room_requested.disconnect(_on_next_room_requested)
	GameEvents.room_cleared.disconnect(_on_room_cleared)

## Зона у выхода сработала: терминал и триггеры старой комнаты умирают
## вместе со стиранием её клеток. Сносим её и создаём следующую.
func _on_next_room_requested() -> void:
	destroy_previous_room()
	generate_next_room()

## Все волны убиты: боевая зона «сгорела», у входа появляются
## зона выхода и терминал.
func _on_room_cleared() -> void:
	var room := _last_room()
	if room == null:
		return
	_clear_trigger(room)
	generate_exit_zone(room)
	destroy_previous_room()
	generate_next_room()

func _emit_room_generated(room: GeneratedRoom) -> void:
	# Факт «комната готова»: слушают PlayerSpawner (room_index == 0),
	# TilemapEnemySpawner (spawn_points) и SaveFlow (чекпоинт).
	GameEvents.room_generated.emit(room.id, room.center_world, room.spawn_points)

# ════════════════════════════════════════════════════════════════════
#  ПУБЛИЧНЫЙ API
# ════════════════════════════════════════════════════════════════════
func generate_next_room() -> GeneratedRoom:
		# Первая комната: центр тела в (0, 0)
		if _rooms.is_empty():
				var first := _build_room_shape()
				_translate_room(first, -first.center)
				_commit_room(first, {})
				_emit_room_generated(first)
				return first

		var prev: GeneratedRoom = _rooms.back()
		var dirs: Array = GRID_DIRS.filter(func(d): return d != -_last_dir)
		for _attempt in max_attempts:
				var dir: Vector2i = dirs[_rng.randi() % dirs.size()]
				var room := _build_room_shape()
				if _try_attach(prev, room, dir):
						_last_dir = dir
						_emit_room_generated(room)
						return room

		push_error("TileMapGenerator: не удалось разместить комнату за %d попыток" % max_attempts)
		return null


func destroy_previous_room() -> void:
		if _rooms.size() < 2:
				return
		var old: GeneratedRoom = _rooms.pop_front()
		var current: GeneratedRoom = _rooms[0]

		var to_erase := {}
		for c in old.cells:
				to_erase[c] = true
		for c in current.corridor:
				to_erase[c] = true
		current.corridor = {}

		for c in to_erase:
				_floor.erase(c)
				var cell := _to_cell(c)
				floor_layer.erase_cell(cell)
				obstacle_low_layer.erase_cell(cell)
				obstacle_high_layer.erase_cell(cell)
				interactive_layer.erase_cell(cell)

		# Стены пересчитываются по оставшемуся полу:
		# у старой комнаты исчезают, проём в текущей закрывается.
		_refresh_walls(_bounds_of(to_erase).grow(2))


## Рисует зону 3x3 из trigger в центре комнаты.
## room = null → последняя сгенерированная комната.
func generate_trigger(room: GeneratedRoom = null) -> bool:
		if room == null:
				room = _last_room()
		if room == null or not _check_interactive(trigger_tile, "trigger_tile"):
				return false

		var cells: Array[Vector2i] = []
		for dx in range(-1, 2):
				for dy in range(-1, 2):
						var c := room.center + Vector2i(dx, dy)
						if not room.cells.has(c) or room.obstacles.has(c):
								push_warning("TileMapGenerator: центр комнаты %d непригоден для триггера (клетка %s)" % [room.id, c])
								return false
						cells.append(c)

		_clear_trigger(room)   # на случай повторного вызова
		for c in cells:
				_paint(interactive_layer, c, trigger_tile)
		room.trigger_cells = cells
		return true


## Ставит terminal: по умолчанию в центр комнаты, at_cell — в конкретную клетку.
## clear_trigger = true → зона trigger убирается целиком.
## clear_trigger = false → остаётся кольцо trigger вокруг терминала.
func generate_terminal(room: GeneratedRoom = null, clear_trigger := false, at_cell := Vector2i.MIN) -> bool:
	if room == null:
		room = _last_room()
	if room == null or not _check_interactive(terminal_tile, "terminal_tile"):
		return false
	var cell := room.center if at_cell == Vector2i.MIN else at_cell
	if not room.cells.has(cell):
		push_warning("TileMapGenerator: клетка терминала %s не является полом" % cell)
		return false

	if clear_trigger:
		_clear_trigger(room)
	else:
		room.trigger_cells.erase(cell)   # клетка перекрывается терминалом
	_paint(interactive_layer, cell, terminal_tile)
	return true


## Зона выхода: exit_trigger_tile 3x3 у входа в комнату, терминал — рядом,
## на 2 клетки вглубь комнаты от центра зоны. Тайлы — Scenes Collection:
## нарисованная клетка сама инстанцирует свою сцену (Trigger/Terminal).
func generate_exit_zone(room: GeneratedRoom = null) -> bool:
	if room == null:
		room = _last_room()
	if room == null or not _check_interactive(exit_trigger_tile, "exit_trigger_tile"):
		return false

	var inward := Vector2i(signi(room.center.x - room.entrance.x), signi(room.center.y - room.entrance.y))
	var zone_center := room.entrance + inward * 2   # 2 клетки вглубь от двери
	var cells: Array[Vector2i] = []
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var c := zone_center + Vector2i(dx, dy)
			if not room.cells.has(c):
				push_warning("TileMapGenerator: зона выхода у клетки %s непригодна" % zone_center)
				return false
			cells.append(c)

	for c in cells:
		_paint(interactive_layer, c, exit_trigger_tile)
	generate_terminal(room, false, zone_center + inward * 2)
	return true


# ════════════════════════════════════════════════════════════════════
#  INTERACTIVE (внутреннее)
# ════════════════════════════════════════════════════════════════════
func _clear_trigger(room: GeneratedRoom) -> void:
		for c in room.trigger_cells:
				interactive_layer.erase_cell(_to_cell(c))
		room.trigger_cells = []


func _last_room() -> GeneratedRoom:
		if _rooms.is_empty():
				push_warning("TileMapGenerator: нет ни одной комнаты")
				return null
		return _rooms.back()


func _check_interactive(tile: TileVariant, tile_name: String) -> bool:
		if interactive_layer == null:
				push_error("TileMapGenerator: interactive_layer не назначен")
				return false
		if tile == null:
				push_error("TileMapGenerator: %s не назначен" % tile_name)
				return false
		return true


# ════════════════════════════════════════════════════════════════════
#  РАЗМЕЩЕНИЕ КОМНАТЫ ОТНОСИТЕЛЬНО ПРЕДЫДУЩЕЙ
# ════════════════════════════════════════════════════════════════════
func _try_attach(prev: GeneratedRoom, room: GeneratedRoom, dir: Vector2i) -> bool:
		var half := _half()
		var perp := Vector2i(absi(dir.y), absi(dir.x))

		var door_a := _find_door(prev, dir)    # на дальней стороне старой комнаты
		if door_a == NO_DOOR:
				return false
		var door_b := _find_door(room, -dir)   # на ближней стороне новой комнаты
		if door_b == NO_DOOR:
				return false

		var gap := _rand_range(room_spacing_range)
		var target_b := door_a + dir * (gap + 1)

		# Коридор: клетки строго между дверями
		var corridor := {}
		for step in range(1, gap + 1):
				for k in range(-half - 1, half + 2):
						if _floor.has(door_a + dir * step + perp * k):
								return false                      # упёрлись в чужое
				for k in range(-half, half + 1):
						corridor[door_a + dir * step + perp * k] = true

		# Новая комната не должна подходить вплотную к чему-либо
		_translate_room(room, target_b - door_b)
		if not _area_is_free(room.cells, ROOM_CLEARANCE):
				return false

		# Успех: только теперь трогаем мир.
		# В старой комнате убираем препятствия (любого типа), мешающие проходу.
		_clear_obstacles(prev, _door_strip(door_a, -dir))

		var reserved := {}
		for c in _door_strip(target_b, dir):
				reserved[c] = true
		room.corridor = corridor
		_commit_room(room, reserved)
		room.entrance_world = _to_world(target_b)
		room.entrance = target_b
		return true


## Ищет клетку «двери» на самой дальней плоскости комнаты в направлении face.
## Требуется, чтобы весь пролёт ширины коридора был полом.
func _find_door(room: GeneratedRoom, face: Vector2i) -> Vector2i:
		var half := _half()
		var perp := Vector2i(absi(face.y), absi(face.x))
		var max_p := -(1 << 30)
		for c in room.cells:
				max_p = maxi(max_p, _proj(c, face))

		var strict: Array[Vector2i] = []
		var loose: Array[Vector2i] = []
		for c in room.cells:
				if _proj(c, face) != max_p:
						continue
				var span_ok := true
				for k in range(-half, half + 1):
						if not room.cells.has(c + perp * k):
								span_ok = false
								break
				if not span_ok:
						continue
				loose.append(c)
				var blocked := false
				for s in _door_strip(c, -face):
						if room.obstacles.has(s):
								blocked = true
								break
				if not blocked:
						strict.append(c)

		var pool := strict if not strict.is_empty() else loose
		if pool.is_empty():
				return NO_DOOR
		return pool[_rng.randi() % pool.size()]


## Зона перед дверью (шире коридора на 1 с каждой стороны), inward — внутрь комнаты.
func _door_strip(door: Vector2i, inward: Vector2i) -> Array[Vector2i]:
		var half := _half() + 1
		var perp := Vector2i(absi(inward.y), absi(inward.x))
		var out: Array[Vector2i] = []
		for d in range(0, door_clear_depth + 1):
				for k in range(-half, half + 1):
						out.append(door + inward * d + perp * k)
		return out


func _area_is_free(cells: Dictionary, radius: int) -> bool:
		for c in cells:
				for dx in range(-radius, radius + 1):
						for dy in range(-radius, radius + 1):
								if _floor.has(c + Vector2i(dx, dy)):
										return false
		return true


# ════════════════════════════════════════════════════════════════════
#  ФОРМА КОМНАТЫ: тело → закутки → закрытие щелей → дыры
# ════════════════════════════════════════════════════════════════════
func _build_room_shape() -> GeneratedRoom:
		var room := GeneratedRoom.new()
		var body := Rect2i(0, 0, _rand_range(body_width_range), _rand_range(body_height_range))
		var cells := {}
		_add_rect(cells, body)

		# 1.2 закутки
		for _i in _rand_range(alcove_count_range):
				_add_rect(cells, _make_alcove(body))

		# Узкие щели между выступами превратились бы в стенку шириной в клетку
		_fill_narrow_gaps(cells)

		# 1.3 дыры
		var c := body.get_center()
		var r := center_clear_radius
		var safe_zone := Rect2i(c - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))
		for _i in _rand_range(hole_count_range):
				for _attempt in 20:
						var size := Vector2i(_rand_range(hole_size_range), _rand_range(hole_size_range))
						var pos := Vector2i(
								_rng.randi_range(body.position.x, body.end.x - size.x),
								_rng.randi_range(body.position.y, body.end.y - size.y))
						var hole := Rect2i(pos, size)
						if hole.intersects(safe_zone):
								continue
						if not _rect_all_in(cells, hole.grow(hole_margin)):
								continue
						for x in range(hole.position.x, hole.end.x):
								for y in range(hole.position.y, hole.end.y):
										cells.erase(Vector2i(x, y))
						break

		room.cells = cells
		room.body = body
		room.center = c
		return room


func _make_alcove(body: Rect2i) -> Rect2i:
		var along := _rand_range(alcove_length_range)
		var depth := _rand_range(alcove_depth_range)
		var attach := 3   # минимум клеток, по которым закуток примыкает к телу
		match _rng.randi() % 4:
				0:  # сверху (-y)
						var x := _rng.randi_range(body.position.x - along + attach, body.end.x - attach)
						return Rect2i(x, body.position.y - depth, along, depth + 1)
				1:  # снизу (+y)
						var x := _rng.randi_range(body.position.x - along + attach, body.end.x - attach)
						return Rect2i(x, body.end.y - 1, along, depth + 1)
				2:  # слева (-x)
						var y := _rng.randi_range(body.position.y - along + attach, body.end.y - attach)
						return Rect2i(body.position.x - depth, y, depth + 1, along)
				_:  # справа (+x)
						var y := _rng.randi_range(body.position.y - along + attach, body.end.y - attach)
						return Rect2i(body.end.x - 1, y, depth + 1, along)


func _fill_narrow_gaps(cells: Dictionary) -> void:
		var b := _bounds_of(cells)
		var to_fill: Array[Vector2i] = []
		for x in range(b.position.x, b.end.x):
				for y in range(b.position.y, b.end.y):
						var c := Vector2i(x, y)
						if not cells.has(c) and _is_narrow_gap(cells, c):
								to_fill.append(c)
		for c in to_fill:
				cells[c] = true


func _is_narrow_gap(cells: Dictionary, c: Vector2i) -> bool:
		for axis in [Vector2i.RIGHT, Vector2i.DOWN]:
				var a := _dist_to_floor(cells, c, -axis)
				var b := _dist_to_floor(cells, c, axis)
				if a > 0 and b > 0 and a + b - 1 <= MAX_NARROW_GAP:
						return true
		return false


func _dist_to_floor(cells: Dictionary, c: Vector2i, dir: Vector2i) -> int:
		for d in range(1, MAX_NARROW_GAP + 1):
				if cells.has(c + dir * d):
						return d
		return 0


# ════════════════════════════════════════════════════════════════════
#  ПРЕПЯТСТВИЯ
#  Сначала высокие, потом низкие. Обе группы используют общие
#  `blocked` (зазоры) и `room.obstacles` (занятые клетки),
#  поэтому друг с другом не пересекаются и не слипаются.
# ════════════════════════════════════════════════════════════════════
func _generate_obstacles(room: GeneratedRoom, reserved: Dictionary) -> void:
		if obstacle_shapes.is_empty():
				return
		var blocked: Dictionary = reserved.duplicate()
		var bounds := _bounds_of(room.cells)
		var r := center_clear_radius
		var center_zone := Rect2i(room.center - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))

		_scatter_obstacles(room, blocked, bounds, center_zone, obstacle_high_count_range, true)
		_scatter_obstacles(room, blocked, bounds, center_zone, obstacle_low_count_range, false)


func _scatter_obstacles(room: GeneratedRoom, blocked: Dictionary, bounds: Rect2i,
				center_zone: Rect2i, count_range: Vector2i, high: bool) -> void:
		var list: Array[TileVariant] = obstacles_high if high else obstacles_low
		var layer: TileMapLayer = obstacle_high_layer if high else obstacle_low_layer
		if list.is_empty() or layer == null:
				return

		for _i in _rand_range(count_range):
				for _attempt in 30:
						var shape := _random_shape()
						var size := _shape_size(shape)
						var origin := Vector2i(
								_rng.randi_range(bounds.position.x, maxi(bounds.position.x, bounds.end.x - size.x)),
								_rng.randi_range(bounds.position.y, maxi(bounds.position.y, bounds.end.y - size.y)))
						if _can_place_shape(room, shape, origin, blocked, center_zone):
								_place_shape(room, shape, origin, blocked, list, layer)
								break


func _can_place_shape(room: GeneratedRoom, shape: Array[Vector2i], origin: Vector2i,
				blocked: Dictionary, center_zone: Rect2i) -> bool:
		for s in shape:
				var c := origin + s
				if not room.cells.has(c) or blocked.has(c) or center_zone.has_point(c):
						return false
				if not _has_clearance(room.cells, c, obstacle_wall_margin):
						return false
		return true


func _place_shape(room: GeneratedRoom, shape: Array[Vector2i], origin: Vector2i,
				blocked: Dictionary, list: Array[TileVariant], layer: TileMapLayer) -> void:
		var shape_set := {}
		for s in shape:
				shape_set[s] = true

		for s in shape:
				var mask := 0
				for bit in DIR_BITS:
						if shape_set.has(s + DIR_VECTORS[bit]):
								mask |= bit
				var c := origin + s
				room.obstacles[c] = true
				_paint(layer, c, _pick_variant(list, mask))
				for dx in range(-obstacle_spacing, obstacle_spacing + 1):
						for dy in range(-obstacle_spacing, obstacle_spacing + 1):
								blocked[c + Vector2i(dx, dy)] = true


func _random_shape() -> Array[Vector2i]:
		var shape_name: String = obstacle_shapes[_rng.randi() % obstacle_shapes.size()]
		var rows: Array = SHAPES.get(shape_name, SHAPES["dot"])
		var cells: Array[Vector2i] = []
		for y in rows.size():
				var row: String = rows[y]
				for x in row.length():
						if row[x] == "#":
								cells.append(Vector2i(x, y))

		for _r in _rng.randi_range(0, 3):                       # поворот на 90°
				for i in cells.size():
						cells[i] = Vector2i(-cells[i].y, cells[i].x)
		if _rng.randf() < 0.5:                                   # отражение
				for i in cells.size():
						cells[i] = Vector2i(-cells[i].x, cells[i].y)

		var mn := Vector2i(1 << 30, 1 << 30)
		for c in cells:
				mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
		for i in cells.size():
				cells[i] -= mn
		return cells


func _shape_size(shape: Array[Vector2i]) -> Vector2i:
		var mx := Vector2i.ZERO
		for c in shape:
				mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
		return mx + Vector2i.ONE


func _clear_obstacles(room: GeneratedRoom, cells: Array[Vector2i]) -> void:
		for c in cells:
				if room.obstacles.has(c):
						room.obstacles.erase(c)
						var cell := _to_cell(c)
						obstacle_low_layer.erase_cell(cell)
						obstacle_high_layer.erase_cell(cell)


# ════════════════════════════════════════════════════════════════════
#  ОТРИСОВКА
# ════════════════════════════════════════════════════════════════════
func _commit_room(room: GeneratedRoom, reserved: Dictionary) -> void:
		room.id = _next_id
		_next_id += 1

		for c in room.cells:
				_floor[c] = true
		for c in room.corridor:
				_floor[c] = true
		for c in room.cells:
				_paint(floor_layer, c, _pick_variant(floor_tiles, 0))
		for c in room.corridor:
				_paint(floor_layer, c, _pick_variant(floor_tiles, 0))

		_generate_obstacles(room, reserved)

		# Стены пересчитываем только вокруг нового. Старая комната меняется
		# лишь там, где в её стене появился проём под коридор.
		var all := room.cells.duplicate()
		all.merge(room.corridor)
		_refresh_walls(_bounds_of(all).grow(2))

		room.center_world = _to_world(room.center)
		room.entrance_world = room.center_world
		room.entrance = room.center
		room.spawn_points = _pick_spawn_points(room)
		_rooms.append(room)

		if auto_trigger:
				generate_trigger(room)


func _refresh_walls(region: Rect2i) -> void:
		for x in range(region.position.x, region.end.x):
				for y in range(region.position.y, region.end.y):
						var c := Vector2i(x, y)
						wall_layer.erase_cell(_to_cell(c))
						if _is_wall(c):
								_paint_wall(c)


## Стена = клетка без пола, рядом (в т.ч. по диагонали) с полом.
func _is_wall(c: Vector2i) -> bool:
		if _floor.has(c):
				return false
		for dx in range(-1, 2):
				for dy in range(-1, 2):
						if (dx != 0 or dy != 0) and _floor.has(c + Vector2i(dx, dy)):
								return true
		return false


func _paint_wall(c: Vector2i) -> void:
		var conn := 0     # с каких сторон есть соседние стены
		var facing := 0   # с каких сторон есть пол
		for bit in DIR_BITS:
				var n: Vector2i = c + DIR_VECTORS[bit]
				if _is_wall(n):
						conn |= bit
				if _floor.has(n):
						facing |= bit

		var is_straight := (conn == (DIR_N | DIR_S) or conn == (DIR_E | DIR_W)) and facing != 0
		var variant: TileVariant
		if is_straight:
				variant = _pick_variant(wall_segments, facing)
				if variant == null:
						variant = _pick_variant(wall_pillars, conn)
		else:
				variant = _pick_variant(wall_pillars, conn)
				if variant == null:
						variant = _pick_variant(wall_segments, facing)
		_paint(wall_layer, c, variant)


func _paint(layer: TileMapLayer, c: Vector2i, v: TileVariant) -> void:
		if layer == null:
				push_error("TileMapGenerator: _paint вызван с пустым слоем")
				return
		if v == null:
				return   # нет подходящего варианта, проверь массивы тайлов
		layer.set_cell(_to_cell(c), v.source_id, v.atlas_coords, v.alternative_tile)


# ════════════════════════════════════════════════════════════════════
#  ВЫБОР ТАЙЛА ПО НАПРАВЛЕНИЮ
#  Приоритет: точное совпадение → вариант, покрывающий маску
#  (наименее «лишний») → ALL → наибольшее пересечение → любой.
# ════════════════════════════════════════════════════════════════════
func _pick_variant(list: Array[TileVariant], mask: int) -> TileVariant:
		if list.is_empty():
				return null
		var pool: Array = []
		if mask != 0:
				pool = list.filter(func(v: TileVariant): return v.directions == mask)
				if pool.is_empty():
						var best := 99
						for v in list:
								if v.directions != 0 and (v.directions & mask) == mask:
										best = mini(best, _bits(v.directions))
						pool = list.filter(func(v: TileVariant):
								return v.directions != 0 and (v.directions & mask) == mask and _bits(v.directions) == best)
		if pool.is_empty():
				pool = list.filter(func(v: TileVariant): return v.directions == 0)
		if pool.is_empty():
				var best_overlap := 0
				for v in list:
						best_overlap = maxi(best_overlap, _bits(v.directions & mask))
				pool = list.filter(func(v: TileVariant): return _bits(v.directions & mask) == best_overlap)
		return _weighted(pool)


func _weighted(pool: Array) -> TileVariant:
		var total := 0.0
		for v in pool:
				total += maxf(v.weight, 0.0)
		if total <= 0.0:
				return pool[0]
		var roll := _rng.randf() * total
		for v in pool:
				roll -= maxf(v.weight, 0.0)
				if roll <= 0.0:
						return v
		return pool.back()


func _bits(m: int) -> int:
		return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1) + ((m >> 3) & 1)


# ════════════════════════════════════════════════════════════════════
#  СПАВН
# ════════════════════════════════════════════════════════════════════
func _pick_spawn_points(room: GeneratedRoom) -> Array[Vector2]:
		var candidates: Array[Vector2i] = []
		for c in room.cells:
				if room.obstacles.has(c) or not _has_clearance(room.cells, c, 1):
						continue
				if Vector2(c).distance_to(Vector2(room.center)) <= center_clear_radius:
						continue
				candidates.append(c)
		_shuffle(candidates)
		var result: Array[Vector2] = []
		for i in mini(spawn_point_count, candidates.size()):
				result.append(_to_world(candidates[i]))
		return result


# ════════════════════════════════════════════════════════════════════
#  ДИАГНОСТИКА НАСТРОЕК (пишет в консоль, ничего не блокирует)
# ════════════════════════════════════════════════════════════════════
func _validate_setup() -> bool:
	var ok := true
	var named_layers := {
			"floor_layer": floor_layer,
			"wall_layer": wall_layer,
			"obstacle_low_layer": obstacle_low_layer,
			"obstacle_high_layer": obstacle_high_layer,
			"interactive_layer": interactive_layer,
	}
	var seen := {}
	for n in named_layers:
			var l: TileMapLayer = named_layers[n]
			if l == null:
					push_error("TileMapGenerator: %s не назначен" % n)
					ok = false
					continue
			if l.tile_set == null:
					push_error("TileMapGenerator: у %s нет TileSet" % n)
					ok = false
			if seen.has(l):
					push_error("TileMapGenerator: %s и %s указывают на один и тот же слой" % [seen[l], n])
					ok = false
			seen[l] = n

	ok = _check_variants("floor_tiles", floor_tiles, floor_layer) and ok
	ok = _check_variants("wall_pillars", wall_pillars, wall_layer) and ok
	ok = _check_variants("wall_segments", wall_segments, wall_layer) and ok
	ok = _check_variants("obstacles_low", obstacles_low, obstacle_low_layer) and ok
	ok = _check_variants("obstacles_high", obstacles_high, obstacle_high_layer) and ok

	if trigger_tile == null:
		push_warning("TileMapGenerator: trigger_tile не назначен")
	else:
		ok = _check_variant("trigger_tile", trigger_tile, interactive_layer) and ok
	if exit_trigger_tile == null:
		push_warning("TileMapGenerator: exit_trigger_tile не назначен")
	else:
		ok = _check_variant("exit_trigger_tile", exit_trigger_tile, interactive_layer) and ok
	if terminal_tile == null:
		push_warning("TileMapGenerator: terminal_tile не назначен")
	else:
		ok = _check_variant("terminal_tile", terminal_tile, interactive_layer) and ok
	return ok


func _check_variants(list_name: String, list: Array[TileVariant], layer: TileMapLayer) -> bool:
		if list.is_empty():
				push_warning("TileMapGenerator: %s пустой" % list_name)
				return true
		var ok := true
		for i in list.size():
				if not _check_variant("%s[%d]" % [list_name, i], list[i], layer):
						ok = false
		return ok


func _check_variant(label: String, v: TileVariant, layer: TileMapLayer) -> bool:
		if v == null:
				push_error("TileMapGenerator: %s пустой (null)" % label)
				return false
		if layer == null or layer.tile_set == null:
				return true   # об этом уже сообщено выше
		var ts := layer.tile_set
		if not ts.has_source(v.source_id):
				push_error("TileMapGenerator: %s: в TileSet нет source_id=%d" % [label, v.source_id])
				return false

		var source := ts.get_source(v.source_id)
		if source is TileSetAtlasSource:
				var atlas := source as TileSetAtlasSource
				if not atlas.has_tile(v.atlas_coords):
						push_error("TileMapGenerator: %s: в атласе нет тайла %s (нужны координаты начала тайла)" % [label, v.atlas_coords])
						return false
				if not atlas.has_alternative_tile(v.atlas_coords, v.alternative_tile):
						push_error("TileMapGenerator: %s: у тайла %s нет alternative_tile=%d" % [label, v.atlas_coords, v.alternative_tile])
						return false
		elif source is TileSetScenesCollectionSource:
				var scenes := source as TileSetScenesCollectionSource
				if not scenes.has_scene_tile_id(v.alternative_tile):
						push_error("TileMapGenerator: %s: в источнике сцен нет сцены с ID=%d (alternative_tile = ID сцены)" % [label, v.alternative_tile])
						return false
		return true


# ════════════════════════════════════════════════════════════════════
#  УТИЛИТЫ
# ════════════════════════════════════════════════════════════════════
func _translate_room(room: GeneratedRoom, off: Vector2i) -> void:
		var moved := {}
		for c in room.cells:
				moved[c + off] = true
		room.cells = moved
		room.body.position += off
		room.center += off


func _to_cell(grid_pos: Vector2i) -> Vector2i:
		return Vector2i(int(floor((grid_pos.y - grid_pos.x) / 2.0)), grid_pos.x + grid_pos.y)


func _to_world(grid_pos: Vector2i) -> Vector2:
		return floor_layer.to_global(floor_layer.map_to_local(_to_cell(grid_pos)))


func _add_rect(cells: Dictionary, rect: Rect2i) -> void:
		for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
						cells[Vector2i(x, y)] = true


func _rect_all_in(cells: Dictionary, rect: Rect2i) -> bool:
		for x in range(rect.position.x, rect.end.x):
				for y in range(rect.position.y, rect.end.y):
						if not cells.has(Vector2i(x, y)):
								return false
		return true


func _has_clearance(cells: Dictionary, c: Vector2i, margin: int) -> bool:
		for dx in range(-margin, margin + 1):
				for dy in range(-margin, margin + 1):
						if not cells.has(c + Vector2i(dx, dy)):
								return false
		return true


func _bounds_of(cells: Dictionary) -> Rect2i:
		var mn := Vector2i(1 << 30, 1 << 30)
		var mx := Vector2i(-(1 << 30), -(1 << 30))
		for c in cells:
				mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
				mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
		return Rect2i(mn, mx - mn + Vector2i.ONE)


func _proj(c: Vector2i, d: Vector2i) -> int:
		return c.x * d.x + c.y * d.y


func _half() -> int:
		return corridor_width >> 1


func _rand_range(v: Vector2i) -> int:
		return _rng.randi_range(v.x, v.y)


func _shuffle(arr: Array) -> void:
		for i in range(arr.size() - 1, 0, -1):
				var j := _rng.randi_range(0, i)
				var t = arr[i]
				arr[i] = arr[j]
				arr[j] = t
