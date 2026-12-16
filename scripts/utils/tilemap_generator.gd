class_name TileMapGenerator extends Node2D

# ════════════════════════════════════════════════════════════════════
#  ОДНА КОМНАТА
#  Старт: сразу генерируется и проявляется из глитчей ПЕРВАЯ комната,
#  игрок появляется в её центре. Площадка-триггер 3x3 при старте НЕ
#  ставится — бой в первой комнате начинается по нажатию Play (геймплей
#  разблокируется сигналами gameplay_locked/unlocked). После зачистки
#  комнаты площадка проявляется из глитчей (GameEvents.room_cleared) —
#  и дальше цикл обычный. Игрок выстоял на площадке →
#  GameEvents.battle_requested:
#    1. площадка триггера и старая комната (если есть) испаряются
#       в глитчах: площадка к центру, комната от дальних краёв к игроку;
#    2. строится новая комната, проявляется из глитча расширяющимся
#       кольцом от центра;
#    3. emit room_generated → начинается бой.
#  Все волны убиты → GameEvents.room_cleared → площадка проявляется
#  из глитча, рядом с ней на свободной клетке в 1 блоке — терминал
#  (тоже проявляется из глитчей, со своей копией материала),
#  и только потом Trigger снова активен.
#
#  Растворение площадки привязано к удержанию триггера: TileMapGenerator
#  в _process ведёт reveal_radius площадки по Trigger.get_progress(),
#  поэтому глитч стартует с первого кадра стояния и плавно откатывается,
#  если игрок ушёл. Фронт анимации — uniform reveal_radius в шейдере
#  (расстояние от центра в клетках решётки). Тайлы ставятся сразу,
#  видимость решает шейдер.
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
const MAX_NARROW_GAP := 2 # щели пола уже этого значения закрашиваются
const MASK_PAD := 4 # запас маски глитча вокруг занятых клеток
const MAX_LEVELS := 16 # должно совпадать с шейдером
const WALL_MARGIN := 2.5 # запас радиуса на стены вокруг комнаты

const SHAPES := {
				"dot": ["#"],
				"I": ["####"],
				"I3": ["###"],
				"L": ["###", "#..", "#.."], # «Г»
				"U": ["###", "#.#"], # «П»
				"T": ["###", ".#.", ".#."],
				"plus": [".#.", "###", ".#."],
				"square": ["##", "##"],
				"Z": ["##.", ".##"],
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
## Площадка триггера и терминал. Получает ОТДЕЛЬНУЮ копию glitch_material.
@export var interactive_layer: TileMapLayer

@export_group("Tiles")
@export var floor_tiles: Array[TileVariant] = []
## directions = с каких сторон к колонне подходят соседние стены.
@export var wall_pillars: Array[TileVariant] = []
## directions = куда смотрит стена (где пол).
@export var wall_segments: Array[TileVariant] = []
@export var obstacles_low: Array[TileVariant] = []
@export var obstacles_high: Array[TileVariant] = []

@export_group("Glitch")
## Общий ShaderMaterial (rain_glitch_tileset.tres). Генератор сам назначит
## его слоям, а для interactive_layer сделает копию.
@export var glitch_material: ShaderMaterial
## Время проявления комнаты (сек).
@export var reveal_time := 1.4
## Время испарения старой комнаты (сек).
@export var dissolve_time := 1.0
## Время появления/исчезновения площадки триггера (сек).
@export var pad_time := 0.7
## Ширина глитч-полосы у фронта комнаты (в клетках).
@export var reveal_width := 3.0
## То же для площадки триггера.
@export var pad_glitch_width := 1.5
## Насколько полоса площадки расширяется к моменту полного удержания
## (плавный и динамичный глитч: чем дольше стоит игрок, тем глубже помехи).
@export var pad_glitch_width_gain := 2.0

@export_group("Terminal")
## Сцена терминала. После зачистки комнаты спавнится рядом с триггером
## (в 1 блоке от площадки) и проявляется из глитчей. При перегенерации
## комнаты растворяется вместе с ней.
@export var terminal_scene: PackedScene
## Время появления/растворения терминала (сек).
@export var terminal_time := 0.7
## Радиус проявления терминала (в клетках решётки, от его клетки).
@export var terminal_reveal_radius := 2.2
## Ширина глитч-полосы у фронта терминала (в клетках).
@export var terminal_glitch_width := 1.2
## Запасные кольца поиска клетки терминала, если все клетки в 1 блоке заняты.
@export var terminal_ring_fallback := 3

@export_group("Interactive")
## ATLAS-тайл площадки (рисуется 3x3 вокруг spawn_cell).
## Сцена-тайл не подойдёт: шейдер слоя на сцены не действует.
@export var trigger_tile: TileVariant
## Клетка триггера, игрока и центра каждой комнаты.
@export var spawn_cell := Vector2i.ZERO
## Больше не используется для спавна: терминал появляется сценой
## terminal_scene со своим глитч-материалом (шейдер слоя на сцены
## не действует). Оставлен для обратной совместимости.
@export var terminal_tile: TileVariant

@export_group("Room body")
@export var body_width_range := Vector2i(12, 16)
@export var body_height_range := Vector2i(12, 16)

@export_group("Alcoves")
@export var alcove_count_range := Vector2i(1, 3)
@export var alcove_length_range := Vector2i(4, 7)
@export var alcove_depth_range := Vector2i(3, 5)

@export_group("Holes")
@export var hole_count_range := Vector2i(0, 2)
@export var hole_size_range := Vector2i(2, 4)
@export var hole_margin := 3

@export_group("Obstacles")
@export var obstacle_high_count_range := Vector2i(1, 3)
@export var obstacle_low_count_range := Vector2i(2, 4)
@export var obstacle_shapes: Array[String] = ["dot", "I", "I3", "L", "U", "T", "plus", "square", "Z"]
@export var obstacle_wall_margin := 2
@export var obstacle_spacing := 2
## Свободная зона вокруг центра. Не меньше 2, иначе площадка 3x3 не поместится.
@export var center_clear_radius := 3

@export_group("Misc")
@export var spawn_point_count := 10
## 0 = случайный сид.
@export var random_seed := 0


# ════════════════════════════════════════════════════════════════════
#  ДАННЫЕ
# ═══════════════════════════════════════════════════════E═════════════
class GeneratedRoom extends RefCounted:
				var id := 0
				var cells := {} # Vector2i -> true, пол
				var obstacles := {} # Vector2i -> true, все препятствия
				var obstacle_paint := {} # Vector2i -> [high: bool, TileVariant]
				var body := Rect2i()
				var center := Vector2i.ZERO
				var center_world := Vector2.ZERO
				var spawn_points: Array[Vector2] = []

var _room: GeneratedRoom
var _floor := {} # Vector2i -> true, пол текущей комнаты (для стен)
var _next_id := 0
var _rng := RandomNumberGenerator.new()
var _busy := false

var _pad_material: ShaderMaterial
var _room_radius := 0.0
var _pad_radius := 0.0
## Идёт испарение мира перед выходом в главное меню (quit_button).
var _evaporating := false

# ── терминал ──
var _terminal: Node2D
var _terminal_dying: Node2D
var _terminal_material: ShaderMaterial
var _terminal_fx_tween: Tween
var _terminal_radius := 0.0
var _terminal_center := Vector2.ZERO
var _tile_size := Vector2(48, 24)
var _grid_origin := Vector2.ZERO
var _center_lattice := Vector2.ZERO


func _enter_tree() -> void:
				GameEvents.battle_requested.connect(_on_battle_requested)
				GameEvents.room_cleared.connect(_on_room_cleared)
				GameEvents.terminal_consumed.connect(_on_terminal_consumed)
				GameEvents.world_evaporate_requested.connect(_on_world_evaporate_requested)


func _exit_tree() -> void:
				GameEvents.battle_requested.disconnect(_on_battle_requested)
				GameEvents.room_cleared.disconnect(_on_room_cleared)
				GameEvents.terminal_consumed.disconnect(_on_terminal_consumed)
				GameEvents.world_evaporate_requested.disconnect(_on_world_evaporate_requested)


func _ready() -> void:
				if random_seed == 0:
								_rng.randomize()
				else:
								_rng.seed = random_seed
				_validate_setup()
				_setup_glitch()
				# Страховка от статичного состояния прошлого запуска (Trigger
				# держит состояние площадки в static-переменных).
				Trigger.set_pad_active(false)
				_set_room_radius(0.0)
				_set_pad_radius(0.0)
				_generate_first_room()


## Первая комната: генерируется СРАЗУ при запуске игры и проявляется из
## глитчей, пока открыт menu_main. Площадка триггера при старте НЕ
## ставится — она не нужна: появится после зачистки этой комнаты
## (_on_room_cleared), как и на всех следующих.
func _generate_first_room() -> void:
				_busy = true
				_set_room_radius(0.0) # тайлы ставятся невидимыми → фронт растёт
				var room := _build_room_data()
				_paint_room(room)
				_refresh_glitch_mask()

				# Реальное время (GlitchFx.tween_real): проявление доезжает
				# до конца при любом состоянии времени.
				var reveal := GlitchFx.tween_real(self, reveal_time,
								[{setter = _set_room_radius, from = 0.0, to = _room_full_radius(room)}])
				reveal.finished.connect(_on_first_room_revealed)


## Первая комната проявилась — сообщаем о ней: SaveFlow ставит чекпоинт,
## TilemapEnemySpawner запоминает бой (стартует после нажатия Play).
func _on_first_room_revealed() -> void:
				if not is_inside_tree():
								return
				if _room != null:
								GameEvents.room_generated.emit(_room.id, _room.center_world, _room.spawn_points)
				_busy = false


## quit_button в menu_pause: испаряем в глитчах ВЕСЬ мир — комнату,
## площадку, терминал (сжатие reveal-радиусов) и всех актёров с предметами
## (игрок, враги, оружие, пули). Реальное время: во время испарения игра
## стоит на паузе под menu_pause и Engine.time_scale = 0. По завершении
## шлём world_evaporated — Menu перезагрузит сцену.
func _on_world_evaporate_requested() -> void:
				if _evaporating:
								return
				_evaporating = true
				Trigger.set_pad_active(false)
				_kill_terminal_fx()

				var entries: Array = [
								{setter = _set_room_radius, from = _room_radius, to = 0.0},
								{setter = _set_pad_radius, from = _pad_radius, to = 0.0},
				]
				if _terminal_material != null and (is_instance_valid(_terminal) or is_instance_valid(_terminal_dying)):
								entries.append({setter = _set_terminal_radius, from = _terminal_radius, to = 0.0})
				var radii := GlitchFx.tween_real(self, dissolve_time, entries)

				# Актёры и предметы: всё поддерево текущей сцены, КРОМЕ меню
				# (своя анимация) и TilemapGenerator (слои ведут радиусы выше).
				var menu := get_node_or_null("../Menu")
				var actors := GlitchFx.evaporate(self, [get_tree().current_scene],
																dissolve_time, [menu, self])

				await radii.finished
				await actors.finished
				if not is_inside_tree():
								return
				GameEvents.world_evaporated.emit()

# ════════════════════════════════════════════════════════════════════
#  ЦИКЛ
# ════════════════════════════════════════════════════════════════════
func _on_battle_requested() -> void:
				if _busy:
								return
				_busy = true

				# Площадка уже растворена (_process ведёт её радиус по удержанию),
				# поэтому сразу испаряем старую комнату; терминал уходит с её фронтом.
				_dissolve_terminal()
				if _room != null:
								var out := create_tween()
								out.tween_method(_set_room_radius, _room_radius, 0.0, dissolve_time)
								await out.finished
								if not is_inside_tree():
												return
				_on_terminal_gone() # терминал растворился вместе с комнатой

				# 2. Новая комната (без изменений) ...

				# 2. Новая комната: радиус 0 → тайлы ставятся невидимыми → фронт растёт.
				_erase_pad()
				_clear_room_tiles()
				_set_room_radius(0.0)
				var room := _build_room_data()
				_paint_room(room)
				_refresh_glitch_mask()

				var into := create_tween()
				into.tween_method(_set_room_radius, 0.0, _room_full_radius(room), reveal_time)
				await into.finished
				if not is_inside_tree():
								return

				GameEvents.room_generated.emit(room.id, room.center_world, room.spawn_points)
				_busy = false


## Бой окончен: площадка проявляется из глитча, рядом собирается терминал,
## затем триггер снова активен.
func _on_room_cleared() -> void:
				_set_pad_radius(0.0) # тайлы появятся невидимыми
				_paint_pad()
				_refresh_glitch_mask() # маска должна знать о новых клетках

				# Терминал спавним отложенно: room_cleared может прилететь из
				# физического колбэка, а для проверки клетки нужен direct_space_state.
				_spawn_terminal.call_deferred()

				var tw := create_tween()
				tw.tween_method(_set_pad_radius, 0.0, _pad_full_radius(), pad_time)
				await tw.finished
				if not is_inside_tree():
								return

				Trigger.set_pad_active(true)


func _process(_delta: float) -> void:
				# Площадка тает и собирается синхронно с удержанием триггера:
				# эффект стартует с первого кадра стояния и плавно откатывается,
				# когда игрок ушёл. Пока идёт бой/перегенерация, радиусом правят
				# твины генератора.
				if _busy or not Trigger.is_pad_active():
								return
				var p := Trigger.get_progress()
				_set_pad_radius(_pad_full_radius() * (1.0 - p))
				if _pad_material != null:
								_pad_material.set_shader_parameter(&"reveal_width",
																pad_glitch_width * (1.0 + pad_glitch_width_gain * p))


# ════════════════════════════════════════════════════════════════════
#  ПУБЛИЧНЫЙ API
# ════════════════════════════════════════════════════════════════════
## Точка спавна игрока и позиция триггера (центр комнаты).
func get_spawn_world_pos() -> Vector2:
				return _to_world(spawn_cell)


## Ставит terminal в клетку комнаты. Вызов сейчас отключён.
func generate_terminal(room: GeneratedRoom = null, at_cell := Vector2i.MIN) -> bool:
				if room == null:
								room = _room
				if room == null or interactive_layer == null or terminal_tile == null:
								push_error("TileMapGenerator: нет комнаты, interactive_layer или terminal_tile")
								return false
				var cell := room.center if at_cell == Vector2i.MIN else at_cell
				if not room.cells.has(cell):
								push_warning("TileMapGenerator: клетка терминала %s не является полом" % cell)
								return false
				_paint(interactive_layer, cell, terminal_tile)
				return true


# ════════════════════════════════════════════════════════════════════
#  ГЛИТЧ: МАТЕРИАЛЫ И РАДИУСЫ
# ════════════════════════════════════════════════════════════════════
func _setup_glitch() -> void:
				if floor_layer == null:
								return
				if floor_layer.tile_set != null:
								_tile_size = Vector2(floor_layer.tile_set.tile_size)
				_grid_origin = floor_layer.to_global(floor_layer.map_to_local(Vector2i.ZERO))
				_center_lattice = _world_to_lattice(get_spawn_world_pos())

				if glitch_material == null:
								return
				_pad_material = glitch_material.duplicate() as ShaderMaterial
				# edge_heights обычно заполняет другой скрипт; копируем то, что уже есть.
				var heights = glitch_material.get_shader_parameter("edge_heights")
				if heights != null:
								_pad_material.set_shader_parameter("edge_heights", heights)

				for l in [floor_layer, wall_layer, obstacle_low_layer, obstacle_high_layer]:
								if l != null:
												l.material = glitch_material
				if interactive_layer != null:
								interactive_layer.material = _pad_material

				var h := _tile_size * 0.5
				_set_both(&"tile_w", _tile_size.x)
				_set_both(&"tile_h", _tile_size.y)
				_set_both(&"cell_u", Vector2(h.x, h.y))
				_set_both(&"cell_v", Vector2(-h.x, h.y))
				_set_both(&"grid_origin", _grid_origin)
				_set_both(&"reveal_enabled", true)
				_set_both(&"reveal_center", _center_lattice)
				glitch_material.set_shader_parameter(&"reveal_width", reveal_width)
				_pad_material.set_shader_parameter(&"reveal_width", pad_glitch_width)


func _set_both(param: StringName, value: Variant) -> void:
				for m: ShaderMaterial in [glitch_material, _pad_material, _terminal_material]:
								if m != null:
												m.set_shader_parameter(param, value)


func _set_room_radius(r: float) -> void:
				_room_radius = r
				if glitch_material != null:
								glitch_material.set_shader_parameter(&"reveal_radius", r)


func _set_pad_radius(r: float) -> void:
				_pad_radius = r
				if _pad_material != null:
								_pad_material.set_shader_parameter(&"reveal_radius", r)


## Площадка 3x3: самая дальняя клетка на расстоянии ~1.42 + запас на полосу глитча.
func _pad_full_radius() -> float:
				return 2.0 + pad_glitch_width


func _room_full_radius(room: GeneratedRoom) -> float:
				var far := 0.0
				for c in room.cells:
								far = maxf(far, Vector2(c - room.center).length())
				return far + WALL_MARGIN + reveal_width


## Мир → координаты решётки (те же формулы, что в _refresh_glitch_mask и шейдере).
func _world_to_lattice(world: Vector2) -> Vector2:
				var h := _tile_size * 0.5
				var p := world - _grid_origin
				return Vector2((p.x / h.x + p.y / h.y) * 0.5, (p.y / h.y - p.x / h.x) * 0.5)


# ════════════════════════════════════════════════════════════════════
#  ТРИГГЕР
# ════════════════════════════════════════════════════════════════════

const PAD_HALF := 1 # 3x3

func grid_to_isometric(grid_pos: Vector2i) -> Vector2i:
				return Vector2i(int(floor((grid_pos.y - grid_pos.x) / 2.0)), grid_pos.x + grid_pos.y)

func _pad_cells() -> Array[Vector2i]:
				var cells: Array[Vector2i] = []
				for dx in range(-PAD_HALF, PAD_HALF + 1):
								for dy in range(-PAD_HALF, PAD_HALF + 1):
												# та же конвертация, что у остальных тайлов; если spawn_cell у тебя
												# уже в координатах карты — убери grid_to_isometric
												cells.append(grid_to_isometric(spawn_cell + Vector2i(dx, dy)))
				return cells

func _paint_pad() -> void:
				if trigger_tile == null:
								return
				for c in _pad_cells():
								interactive_layer.set_cell(c, trigger_tile.source_id,
																trigger_tile.atlas_coords, trigger_tile.alternative_tile)

func _erase_pad() -> void:
				for c in _pad_cells():
								interactive_layer.erase_cell(c)


# ════════════════════════════════════════════════════════════════════
#  ТЕРМИНАЛ
#  Появляется после зачистки комнаты: спавнится на свободной клетке
#  в 1 блоке от площадки триггера (с проверкой пола, препятствий и
#  физического пересечения) и проявляется из глитчей расширяющимся
#  кольцом от своей клетки — для этого у его спрайта своя копия
#  glitch_material с индивидуальными reveal_center / reveal_radius.
#  При battle_requested (перегенерация комнаты) растворяется в глитчах.
# ════════════════════════════════════════════════════════════════════

func _spawn_terminal() -> void:
				_kill_terminal_fx()
				if is_instance_valid(_terminal):
								_terminal.queue_free()
				_terminal = null
				if is_instance_valid(_terminal_dying):
								_terminal_dying.queue_free()
				_terminal_dying = null

				var scene := terminal_scene
				if scene == null:
								scene = load("res://scenes/interactive/terminal.tscn")
				if scene == null:
								push_warning("TileMapGenerator: terminal_scene не назначен — терминал не появится")
								return

				var grid := _pick_terminal_cell()
				if grid == Vector2i.MIN:
								push_warning("TileMapGenerator: рядом с триггером нет свободной клетки для терминала")
								return

				var node := scene.instantiate() as Node2D
				if node == null:
								push_error("TileMapGenerator: terminal_scene не является Node2D")
								return
				var world := _to_world(grid)
				get_tree().current_scene.add_child(node)
				node.global_position = world
				_terminal = node
				_terminal_center = _world_to_lattice(world)
				_setup_terminal_material(node)
				_set_terminal_radius(0.0)

				# Проявление из глитчей: кольцо от клетки терминала.
				_terminal_fx_tween = create_tween()
				_terminal_fx_tween.tween_method(_set_terminal_radius, 0.0, terminal_reveal_radius, terminal_time)


func _dissolve_terminal() -> void:
				_kill_terminal_fx()
				if not is_instance_valid(_terminal):
								return
				_terminal_dying = _terminal
				_terminal = null
				if glitch_material != null:
								var sprite := _find_sprite(_terminal_dying)
								if sprite != null:
												sprite.material = glitch_material


## Терминал использован (игрок забрал предмет): растворяем его собственным
## глитч-материалом (копией) — фронт сжимается к центру клетки терминала —
## и удаляем со сцены. Общий материал комнаты здесь не трогаем.
func _on_terminal_consumed() -> void:
				if not is_instance_valid(_terminal):
								return
				_kill_terminal_fx()
				_terminal_dying = _terminal
				_terminal = null
				_terminal_fx_tween = create_tween()
				_terminal_fx_tween.tween_method(_set_terminal_radius, _terminal_radius, 0.0, terminal_time)
				_terminal_fx_tween.finished.connect(_on_terminal_gone)


func _on_terminal_gone() -> void:
				if is_instance_valid(_terminal_dying):
								_terminal_dying.queue_free()
				_terminal_dying = null


func _kill_terminal_fx() -> void:
				if _terminal_fx_tween != null and _terminal_fx_tween.is_valid() and _terminal_fx_tween.is_running():
								_terminal_fx_tween.kill()


func _set_terminal_radius(r: float) -> void:
				_terminal_radius = r
				if _terminal_material != null:
								_terminal_material.set_shader_parameter(&"reveal_radius", r)


func _setup_terminal_material(node: Node2D) -> void:
				if glitch_material == null:
								push_warning("TileMapGenerator: glitch_material не назначен — терминал появится без глитч-эффекта")
								return
				# Копия общего материала: своя маска не нужна, но нужны reveal_center
				# и reveal_radius, независимые от комнаты.
				_terminal_material = glitch_material.duplicate() as ShaderMaterial
				_terminal_material.set_shader_parameter(&"reveal_enabled", true)
				_terminal_material.set_shader_parameter(&"reveal_center", _terminal_center)
				_terminal_material.set_shader_parameter(&"reveal_width", terminal_glitch_width)
				_set_terminal_radius(0.0)
				var sprite := _find_sprite(node)
				if sprite != null:
								sprite.material = _terminal_material
				else:
								push_warning("TileMapGenerator: у терминала не найден Sprite2D — глитч-эффект не применён")


func _find_sprite(node: Node) -> Sprite2D:
				if node is Sprite2D:
								return node
				for c in node.get_children():
								var s := _find_sprite(c)
								if s != null:
												return s
				return null


## Клетка на кольце Chebyshev-расстояния PAD_HALF + ring от spawn_cell:
## «1 блок от триггера» — первое кольцо за краем площадки 3×3.
## Сначала перебирается ring = 1, при нехватке места — запасные кольца.
func _pick_terminal_cell() -> Vector2i:
				if _room == null:
								return Vector2i.MIN
				for ring in range(1, maxi(terminal_ring_fallback, 1) + 1):
								var candidates: Array[Vector2i] = []
								var reach := PAD_HALF + ring
								for dy in range(-reach, reach + 1):
												for dx in range(-reach, reach + 1):
																if maxi(absi(dx), absi(dy)) != reach:
																				continue
																var g := spawn_cell + Vector2i(dx, dy)
																if not _room.cells.has(g):
																				continue
																if _room.obstacles.has(g):
																				continue
																if not _terminal_cell_free(g):
																				continue
																candidates.append(g)
								if not candidates.is_empty():
												_shuffle(candidates)
												return candidates[0]
				return Vector2i.MIN


## Физическая проверка клетки: терминал не должен пересекаться с другими
## объектами (игрок, враги, предметы и т.п.). Тайлы уже отбракованы по
## данным комнаты (_room.cells / _room.obstacles), поэтому TileMapLayer
## в запросе игнорируются.
func _terminal_cell_free(grid: Vector2i) -> bool:
				var space := get_world_2d().direct_space_state
				if space == null:
								return true
				var shape := CircleShape2D.new()
				shape.radius = mini(_tile_size.x, _tile_size.y) * 0.35
				var q := PhysicsShapeQueryParameters2D.new()
				q.shape = shape
				q.transform = Transform2D(0.0, _to_world(grid))
				q.collide_with_bodies = true
				q.collide_with_areas = false
				q.collision_mask = 0x7FFFFFFF
				for hit in space.intersect_shape(q, 8):
								var col: Object = hit.get("collider")
								if col is TileMapLayer:
												continue
								return false
				return true


# ════════════════════════════════════════════════════════════════════
#  ДАННЫЕ И ОТРИСОВКА КОМНАТЫ
# ════════════════════════════════════════════════════════════════════
func _build_room_data() -> GeneratedRoom:
				var room := _build_room_shape()
				_translate_room(room, spawn_cell - room.center)
				_generate_obstacles(room)
				room.id = _next_id
				_next_id += 1
				room.center_world = _to_world(room.center)
				room.spawn_points = _pick_spawn_points(room)
				_room = room
				return room


## Красит всё сразу. Невидимость до начала проявления обеспечивает радиус 0.
func _paint_room(room: GeneratedRoom) -> void:
				for c in room.cells:
								_floor[c] = true
				for c in room.cells:
								_paint(floor_layer, c, _pick_variant(floor_tiles, 0))
				for c in room.obstacle_paint:
								var job: Array = room.obstacle_paint[c]
								_paint(obstacle_high_layer if job[0] else obstacle_low_layer, c, job[1])
				_refresh_walls(_bounds_of(room.cells).grow(2))


func _clear_room_tiles() -> void:
				_floor.clear()
				_room = null
				for l in [floor_layer, wall_layer, obstacle_low_layer, obstacle_high_layer]:
								if l != null:
												l.clear()


# ════════════════════════════════════════════════════════════════════
#  ФОРМА КОМНАТЫ
# ════════════════════════════════════════════════════════════════════
func _build_room_shape() -> GeneratedRoom:
				var room := GeneratedRoom.new()
				var body := Rect2i(0, 0, _rand_range(body_width_range), _rand_range(body_height_range))
				var cells := {}
				_add_rect(cells, body)

				for _i in _rand_range(alcove_count_range):
								_add_rect(cells, _make_alcove(body))

				_fill_narrow_gaps(cells)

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
				var attach := 3
				match _rng.randi() % 4:
								0:
												var x := _rng.randi_range(body.position.x - along + attach, body.end.x - attach)
												return Rect2i(x, body.position.y - depth, along, depth + 1)
								1:
												var x := _rng.randi_range(body.position.x - along + attach, body.end.x - attach)
												return Rect2i(x, body.end.y - 1, along, depth + 1)
								2:
												var y := _rng.randi_range(body.position.y - along + attach, body.end.y - attach)
												return Rect2i(body.position.x - depth, y, depth + 1, along)
								_:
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
#  ПРЕПЯТСТВИЯ (данные; красятся в _paint_room)
# ════════════════════════════════════════════════════════════════════
func _generate_obstacles(room: GeneratedRoom) -> void:
				if obstacle_shapes.is_empty():
								return
				var blocked: Dictionary = {}
				var bounds := _bounds_of(room.cells)
				var r := center_clear_radius
				var center_zone := Rect2i(room.center - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))
				_scatter_obstacles(room, blocked, bounds, center_zone, obstacle_high_count_range, true)
				_scatter_obstacles(room, blocked, bounds, center_zone, obstacle_low_count_range, false)


func _scatter_obstacles(room: GeneratedRoom, blocked: Dictionary, bounds: Rect2i,
								center_zone: Rect2i, count_range: Vector2i, high: bool) -> void:
				var list: Array[TileVariant] = obstacles_high if high else obstacles_low
				if list.is_empty():
								return
				for _i in _rand_range(count_range):
								for _attempt in 30:
												var shape := _random_shape()
												var size := _shape_size(shape)
												var origin := Vector2i(
																_rng.randi_range(bounds.position.x, maxi(bounds.position.x, bounds.end.x - size.x)),
																_rng.randi_range(bounds.position.y, maxi(bounds.position.y, bounds.end.y - size.y)))
												if _can_place_shape(room, shape, origin, blocked, center_zone):
																_place_shape(room, shape, origin, blocked, list, high)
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
								blocked: Dictionary, list: Array[TileVariant], high: bool) -> void:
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
								room.obstacle_paint[c] = [high, _pick_variant(list, mask)]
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
				for _r in _rng.randi_range(0, 3):
								for i in cells.size():
												cells[i] = Vector2i(-cells[i].y, cells[i].x)
				if _rng.randf() < 0.5:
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


# ════════════════════════════════════════════════════════════════════
#  СТЕНЫ
# ════════════════════════════════════════════════════════════════════
func _refresh_walls(region: Rect2i) -> void:
				for x in range(region.position.x, region.end.x):
								for y in range(region.position.y, region.end.y):
												var c := Vector2i(x, y)
												wall_layer.erase_cell(_to_cell(c))
												if _is_wall(c):
																_paint_wall(c)


func _is_wall(c: Vector2i) -> bool:
				if _floor.has(c):
								return false
				for dx in range(-1, 2):
								for dy in range(-1, 2):
												if (dx != 0 or dy != 0) and _floor.has(c + Vector2i(dx, dy)):
																return true
				return false


func _paint_wall(c: Vector2i) -> void:
				var conn := 0
				var facing := 0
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
								return
				layer.set_cell(_to_cell(c), v.source_id, v.atlas_coords, v.alternative_tile)


# ════════════════════════════════════════════════════════════════════
#  МАСКА ПУСТОТЫ (глитч на кромках). Пересчитывается раз за фазу.
#  R = строка атласа + 1, 0 = пусто.
# ════════════════════════════════════════════════════════════════════
func _refresh_glitch_mask() -> void:
				if glitch_material == null or floor_layer == null:
								return
				var layers := [floor_layer, wall_layer, obstacle_low_layer, obstacle_high_layer, interactive_layer]
				var h := _tile_size * 0.5
				var base: Vector2 = floor_layer.map_to_local(Vector2i.ZERO)
				var entries: Array = []
				var lo := Vector2i(1 << 30, 1 << 30)
				var hi := Vector2i(- (1 << 30), - (1 << 30))
				for l in layers:
								if l == null:
												continue
								for c in l.get_used_cells():
												var p: Vector2 = l.map_to_local(c) - base
												var a := (p.x / h.x + p.y / h.y) * 0.5
												var b := (p.y / h.y - p.x / h.x) * 0.5
												var lat := Vector2i(roundi(a), roundi(b))
												var level := clampi(l.get_cell_atlas_coords(c).y + 1, 1, MAX_LEVELS - 1)
												entries.append([lat, level])
												lo = lo.min(lat)
												hi = hi.max(lat)

				if entries.is_empty():
								_set_both(&"mask_size", Vector2i.ZERO)
								return

				var rect := Rect2i(lo - Vector2i(MASK_PAD, MASK_PAD), hi - lo + Vector2i(1 + 2 * MASK_PAD, 1 + 2 * MASK_PAD))
				var bytes := PackedByteArray()
				bytes.resize(rect.size.x * rect.size.y)
				for e in entries:
								var q: Vector2i = e[0] - rect.position
								var idx := q.y * rect.size.x + q.x
								if e[1] > bytes[idx]:
												bytes[idx] = e[1]
				var img := Image.create_from_data(rect.size.x, rect.size.y, false, Image.FORMAT_R8, bytes)
				_set_both(&"grid_mask", ImageTexture.create_from_image(img))
				_set_both(&"mask_size", rect.size)
				_set_both(&"mask_origin", rect.position)


# ════════════════════════════════════════════════════════════════════
#  ВЫБОР ТАЙЛА ПО НАПРАВЛЕНИЮ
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
#  ДИАГНОСТИКА НАСТРОЕК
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

				if glitch_material == null:
								push_warning("TileMapGenerator: glitch_material не назначен — глитч-анимации не будет")
				if center_clear_radius < 2:
								push_warning("TileMapGenerator: center_clear_radius < 2, площадка 3x3 может задеть препятствия")

				ok = _check_variants("floor_tiles", floor_tiles, floor_layer) and ok
				ok = _check_variants("wall_pillars", wall_pillars, wall_layer) and ok
				ok = _check_variants("wall_segments", wall_segments, wall_layer) and ok
				ok = _check_variants("obstacles_low", obstacles_low, obstacle_low_layer) and ok
				ok = _check_variants("obstacles_high", obstacles_high, obstacle_high_layer) and ok

				if trigger_tile == null:
								push_error("TileMapGenerator: trigger_tile не назначен")
								ok = false
				else:
								ok = _check_variant("trigger_tile", trigger_tile, interactive_layer) and ok
								var src := interactive_layer.tile_set.get_source(trigger_tile.source_id) if interactive_layer != null and interactive_layer.tile_set != null else null
								if src is TileSetScenesCollectionSource:
												push_warning("TileMapGenerator: trigger_tile — сцена-тайл, шейдерный глитч на него не действует")
				if terminal_tile != null:
								ok = _check_variant("terminal_tile", terminal_tile, interactive_layer) and ok
				if terminal_scene == null:
								push_warning("TileMapGenerator: terminal_scene не назначен — терминал после зачистки не появится")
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
								return true
				var ts := layer.tile_set
				if not ts.has_source(v.source_id):
								push_error("TileMapGenerator: %s: в TileSet нет source_id=%d" % [label, v.source_id])
								return false
				var source := ts.get_source(v.source_id)
				if source is TileSetAtlasSource:
								var atlas := source as TileSetAtlasSource
								if not atlas.has_tile(v.atlas_coords):
												push_error("TileMapGenerator: %s: в атласе нет тайла %s" % [label, v.atlas_coords])
												return false
								if not atlas.has_alternative_tile(v.atlas_coords, v.alternative_tile):
												push_error("TileMapGenerator: %s: у тайла %s нет alternative_tile=%d" % [label, v.atlas_coords, v.alternative_tile])
												return false
				elif source is TileSetScenesCollectionSource:
								var scenes := source as TileSetScenesCollectionSource
								if not scenes.has_scene_tile_id(v.alternative_tile):
												push_error("TileMapGenerator: %s: в источнике сцен нет сцены с ID=%d" % [label, v.alternative_tile])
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
				var mx := Vector2i(- (1 << 30), - (1 << 30))
				for c in cells:
								mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y))
								mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
				return Rect2i(mn, mx - mn + Vector2i.ONE)


func _rand_range(v: Vector2i) -> int:
				return _rng.randi_range(v.x, v.y)


func _shuffle(arr: Array) -> void:
				for i in range(arr.size() - 1, 0, -1):
								var j := _rng.randi_range(0, i)
								var t = arr[i]
								arr[i] = arr[j]
								arr[j] = t
