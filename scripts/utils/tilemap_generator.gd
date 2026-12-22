class_name TileMapGenerator extends Node2D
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
const MAX_NARROW_GAP := 2
const FLOOR_NO_NAV_ALTERNATIVE := 1
const MASK_PAD := 4
const MAX_LEVELS := 16
# Период фазы покраски в B-канале маски. Должен совпадать с TRAIL_PERIOD
# в rain_glitch.gdshader: шейдер считает возраст клетки по разности фаз.
const ACTOR_TRAIL_PERIOD := 32.0
# Клетки акторного глитча, которые не обновлялись дольше этого времени (сек),
# вычищаются из маски. Должно быть меньше ACTOR_TRAIL_PERIOD, но больше
# максимального actor_trail_time в шейдере (16 с), чтобы хвост не обрывался.
const ACTOR_GLITCH_CLEANUP := 20.0
# Форма пятна глитча вокруг актёра: [смещение клетки в решётке, сила].
const ACTOR_BLOB: Array = [
		[Vector2i(0, 0), 1.0],
		[Vector2i(1, 0), 0.45], [Vector2i(-1, 0), 0.45],
		[Vector2i(0, 1), 0.45], [Vector2i(0, -1), 0.45],
		[Vector2i(1, 1), 0.25], [Vector2i(-1, 1), 0.25],
		[Vector2i(1, -1), 0.25], [Vector2i(-1, -1), 0.25],
]
const WALL_MARGIN := 2.5
const SHAPES := {
		"dot": ["#"],
		"I": ["####"],
		"I3": ["###"],
		"L": ["###", "#..", "#.."],
		"U": ["###", "#.#"],
		"T": ["###", ".#.", ".#."],
		"plus": [".#.", "###", ".#."],
		"square": ["##", "##"],
		"Z": ["##.", ".##"],
}

@export_group("Layers")
@export var floor_layer: TileMapLayer
@export var wall_layer: TileMapLayer
@export var obstacle_low_layer: TileMapLayer
@export var obstacle_high_layer: TileMapLayer
@export var interactive_layer: TileMapLayer
@export_group("Tiles")
@export var floor_tiles: Array[TileVariant] = []
@export var wall_pillars: Array[TileVariant] = []
@export var wall_segments: Array[TileVariant] = []
@export var obstacles_low: Array[TileVariant] = []
@export var obstacles_high: Array[TileVariant] = []
@export_group("Glitch")
@export var glitch_material: ShaderMaterial
@export var reveal_time := 1.4
@export var dissolve_time := 1.0
@export var pad_time := 0.7
@export var reveal_width := 3.0
@export var pad_glitch_width := 1.5
@export var pad_glitch_width_gain := 2.0
@export_group("Terminal")
@export var terminal_scene: PackedScene
@export var terminal_time := 0.7
@export var terminal_reveal_radius := 2.2
@export var terminal_glitch_width := 1.2
@export var terminal_ring_fallback := 3
@export_group("Interactive")
@export var trigger_tile: TileVariant
@export var spawn_cell := Vector2i.ZERO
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
@export var center_clear_radius := 3
@export_group("Misc")
@export var spawn_point_count := 10
@export var random_seed := 0
@export_group("Pad")
@export_range(0.5, 10.0, 0.1) var pad_hold_time := 1.0
@export_range(0.1, 5.0, 0.1) var pad_release_time := 0.9


class GeneratedRoom:
		extends RefCounted
		var id := 0
		var cells := {}
		var obstacles := {}
		var obstacle_paint := {}
		var body := Rect2i()
		var center := Vector2i.ZERO
		var center_world := Vector2.ZERO
		var spawn_points: Array[Vector2] = []


var _room: GeneratedRoom
var _floor := {}
var _next_id := 0
var _rng := RandomNumberGenerator.new()
var _busy := false
var _pad_material: ShaderMaterial
var _room_radius := 0.0
var _pad_radius := 0.0
var _evaporating := false
var _pad_zone: Area2D
var _pad_active := false
var _pad_hold := 0.0
var _players_on_pad := 0
var _terminal: Node2D
var _terminal_dying: Node2D
var _terminal_material: ShaderMaterial
var _terminal_fx_tween: Tween
var _terminal_radius := 0.0
var _terminal_center := Vector2.ZERO
var _tile_size := Vector2(48, 24)
var _grid_origin := Vector2.ZERO
var _center_lattice := Vector2.ZERO
var _mask_image: Image
var _mask_texture: ImageTexture
var _mask_rect := Rect2i()
var _actor_levels := {}      # Vector2i -> float: сила глитча, записанная в G-канал
var _actor_paint_time := {}  # Vector2i -> float: _mask_time последней покраски клетки
var _actor_fresh := {}       # клетки, освежённые актёрами в текущем кадре
var _mask_time := 0.0        # часы маски: каждый кадр подаются в шейдер (uniform mask_time)
var _actor_cleanup := 0.0    # аккумулятор периодической чистки устаревших клеток


func _enter_tree() -> void:
		GameEvents.battle_requested.connect(_on_battle_requested)
		GameEvents.room_cleared.connect(_on_room_cleared)
		GameEvents.world_evaporate_requested.connect(_on_world_evaporate_requested)
		RunSync.run_restore_finished.connect(_on_run_restore_finished)


func _exit_tree() -> void:
		GameEvents.battle_requested.disconnect(_on_battle_requested)
		GameEvents.room_cleared.disconnect(_on_room_cleared)
		GameEvents.world_evaporate_requested.disconnect(_on_world_evaporate_requested)
		RunSync.run_restore_finished.disconnect(_on_run_restore_finished)


func _ready() -> void:
		if random_seed == 0:
				_rng.randomize()
		else:
				_rng.seed = random_seed
		_validate_setup()
		_setup_glitch()
		_setup_pad_zone()
		_set_room_radius(0.0)
		_set_pad_radius(0.0)
		_generate_first_room()


func _generate_first_room() -> void:
		_busy = true
		_set_room_radius(0.0)
		var room := _build_room_data()
		_paint_room(room)
		_refresh_glitch_mask()
		var reveal := GlitchFx.tween_real(
				self, reveal_time, [{setter = _set_room_radius, from = 0.0, to = _room_full_radius(room)}]
		)
		reveal.finished.connect(_on_first_room_revealed)


func _on_first_room_revealed() -> void:
		if not is_inside_tree():
				return
		if _room != null:
				GameEvents.emit_room_generated(_room.id, _room.center_world, _room.spawn_points)
		_busy = false


## После восстановления забега с сервера продолжаем нумерацию комнат с
## сохранённого номера: следующая сгенерированная комната (первая боевая)
## получит id == restored_room, и TilemapEnemySpawner сэмплирует кривые
## сложности (волны, количество врагов) для правильного номера комнаты.
func _on_run_restore_finished(restored: bool) -> void:
		if not restored:
				return
		if RunSync.restored_room > _next_id:
				_next_id = RunSync.restored_room


func _on_world_evaporate_requested() -> void:
		if _evaporating:
				return
		_evaporating = true
		_deactivate_pad()
		_kill_terminal_fx()
		var entries: Array = [
				{setter = _set_room_radius, from = _room_radius, to = 0.0},
				{setter = _set_pad_radius, from = _pad_radius, to = 0.0},
		]
		if _terminal_material != null and (is_instance_valid(_terminal) or is_instance_valid(_terminal_dying)):
				entries.append({setter = _set_terminal_radius, from = _terminal_radius, to = 0.0})
		var radii := GlitchFx.tween_real(self, dissolve_time, entries)
		var menu := get_node("../Menu")
		var actors := GlitchFx.evaporate(self, [get_tree().current_scene], dissolve_time, [menu, self])
		await radii.finished
		await actors.finished
		if not is_inside_tree():
				return
		GameEvents.emit_world_evaporated()


func _physics_process(delta: float) -> void:
		if not _pad_active:
				return
		if _players_on_pad > 0 and pad_hold_time > 0.0:
				_pad_hold += delta
				if _pad_hold >= pad_hold_time:
						_deactivate_pad()
						GameEvents.emit_battle_requested()
		elif _pad_hold > 0.0:
				var drain_rate := pad_hold_time / maxf(pad_release_time, 0.05)
				_pad_hold = maxf(_pad_hold - delta * drain_rate, 0.0)


func _pad_progress() -> float:
		if pad_hold_time <= 0.0:
				return 0.0
		return clampf(_pad_hold / pad_hold_time, 0.0, 1.0)


func _setup_pad_zone() -> void:
		_pad_zone = Area2D.new()
		_pad_zone.collision_layer = 0
		_pad_zone.collision_mask = 4
		_pad_zone.monitorable = false
		var center := _to_world(spawn_cell)
		for offset in _pad_cell_offsets():
				var shape := CollisionShape2D.new()
				shape.shape = _pad_diamond()
				shape.position = _to_world(spawn_cell + offset) - center
				_pad_zone.add_child(shape)
		add_child(_pad_zone)
		_pad_zone.global_position = center
		_pad_zone.area_entered.connect(_on_pad_area_entered)
		_pad_zone.area_exited.connect(_on_pad_area_exited)


func _pad_cell_offsets() -> Array[Vector2i]:
		var offsets: Array[Vector2i] = []
		for dx in range(-PAD_HALF, PAD_HALF + 1):
				for dy in range(-PAD_HALF, PAD_HALF + 1):
						offsets.append(Vector2i(dx, dy))
		return offsets


func _pad_diamond() -> ConvexPolygonShape2D:
		var diamond := ConvexPolygonShape2D.new()
		diamond.points = PackedVector2Array([Vector2(-24, -1), Vector2(0, 12), Vector2(24, -1), Vector2(0, -12)])
		return diamond


func _on_pad_area_entered(area: Area2D) -> void:
		if area.is_in_group(&"Player"):
				_players_on_pad += 1


func _on_pad_area_exited(area: Area2D) -> void:
		_players_on_pad = maxi(0, _players_on_pad - 1)


func _deactivate_pad() -> void:
		_pad_active = false
		_pad_hold = 0.0


func _on_battle_requested() -> void:
		if _busy:
				return
		_busy = true
		_deactivate_pad()
		_dissolve_terminal_with_room()
		if _room != null:
				var out := create_tween()
				out.tween_method(_set_room_radius, _room_radius, 0.0, dissolve_time)
				# Терминал пропадает тем же фронтом: его радиус reveal идёт в ногу
				# с радиусом комнаты (центр уже перенесён в _dissolve_terminal_with_room).
				if _terminal_material != null and is_instance_valid(_terminal_dying):
						out.parallel().tween_method(_set_terminal_radius, _room_radius, 0.0, dissolve_time)
				await out.finished
				if not is_inside_tree():
						return
		_on_terminal_gone()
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
		GameEvents.emit_room_generated(room.id, room.center_world, room.spawn_points)
		_busy = false


func _on_room_cleared() -> void:
		_set_pad_radius(0.0)
		_paint_pad()
		_refresh_glitch_mask()
		_spawn_terminal.call_deferred()
		var tw := create_tween()
		tw.tween_method(_set_pad_radius, 0.0, _pad_full_radius(), pad_time)
		await tw.finished
		if not is_inside_tree():
				return
		_pad_active = true


func _process(delta: float) -> void:
		_mask_time += delta
		_set_both(&"mask_time", _mask_time)
		_flush_actor_glitch()
		_actor_cleanup += delta
		if _actor_cleanup >= 1.0:
				_actor_cleanup = 0.0
				_cleanup_actor_glitch()
		if _busy or not _pad_active:
				return
		var p := _pad_progress()
		_set_pad_radius(_pad_full_radius() * (1.0 - p))
		if _pad_material != null:
				_pad_material.set_shader_parameter(
						&"reveal_width", pad_glitch_width * (1.0 + pad_glitch_width_gain * p)
				)


var spawn_world_pos: Vector2:
		get:
				return _to_world(spawn_cell)


func _setup_glitch() -> void:
		if floor_layer == null:
				return
		if floor_layer.tile_set != null:
				_tile_size = Vector2(floor_layer.tile_set.tile_size)
		_grid_origin = floor_layer.to_global(floor_layer.map_to_local(Vector2i.ZERO))
		_center_lattice = _world_to_lattice(spawn_world_pos)
		if glitch_material == null:
				return
		_pad_material = glitch_material.duplicate() as ShaderMaterial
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


func _pad_full_radius() -> float:
		return 2.0 + pad_glitch_width


func _room_full_radius(room: GeneratedRoom) -> float:
		var far := 0.0
		for c in room.cells:
				far = maxf(far, Vector2(c - room.center).length())
		return far + WALL_MARGIN + reveal_width


func _world_to_lattice(world: Vector2) -> Vector2:
		var h := _tile_size * 0.5
		var p := world - _grid_origin
		return Vector2((p.x / h.x + p.y / h.y) * 0.5, (p.y / h.y - p.x / h.x) * 0.5)


const PAD_HALF := 1


func grid_to_isometric(grid_pos: Vector2i) -> Vector2i:
		return Vector2i(int(floor((grid_pos.y - grid_pos.x) / 2.0)), grid_pos.x + grid_pos.y)


func _pad_cells() -> Array[Vector2i]:
		var cells: Array[Vector2i] = []
		for dx in range(-PAD_HALF, PAD_HALF + 1):
				for dy in range(-PAD_HALF, PAD_HALF + 1):
						cells.append(grid_to_isometric(spawn_cell + Vector2i(dx, dy)))
		return cells


func _paint_pad() -> void:
		if trigger_tile == null:
				return
		for c in _pad_cells():
				interactive_layer.set_cell(
						c, trigger_tile.source_id, trigger_tile.atlas_coords, trigger_tile.alternative_tile
				)


func _erase_pad() -> void:
		for c in _pad_cells():
				interactive_layer.erase_cell(c)


func _spawn_terminal() -> void:
		_kill_terminal_fx()
		if is_instance_valid(_terminal):
				_terminal.queue_free()
		_terminal = null
		if is_instance_valid(_terminal_dying):
				_terminal_dying.queue_free()
		_terminal_dying = null
		if terminal_scene == null:
				push_warning("TileMapGenerator: terminal_scene is not assigned, no terminal will spawn")
				return
		var scene := terminal_scene
		var grid := _pick_terminal_cell()
		if grid == Vector2i.MIN:
				push_warning("TileMapGenerator: no free cell for the terminal near the trigger")
				return
		var node := scene.instantiate() as Node2D
		if node == null:
				push_error("TileMapGenerator: terminal_scene is not a Node2D")
				return
		var world := _to_world(grid)
		get_tree().current_scene.add_child(node)
		node.global_position = world
		_terminal = node
		_terminal_center = _world_to_lattice(world)
		_setup_terminal_material(node)
		_set_terminal_radius(0.0)
		_terminal_fx_tween = create_tween()
		_terminal_fx_tween.tween_method(_set_terminal_radius, 0.0, terminal_reveal_radius, terminal_time)


func _dissolve_terminal_with_room() -> void:
		_kill_terminal_fx()
		if not is_instance_valid(_terminal):
				return
		_terminal_dying = _terminal
		_terminal = null
		if _terminal_material == null:
				return
		# Терминал пропадает с фронтом исчезновения всей комнаты: его личный
		# материал перецентрируется на общую точку схлопывания комнаты, а его
		# радиус reveal далее ведётся твином радиуса комнаты в
		# _on_battle_requested (свой твин терминалу больше не нужен).
		_terminal_material.set_shader_parameter(&"reveal_center", _center_lattice)
		_set_terminal_radius(_room_radius)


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
				push_warning(
                        "TileMapGenerator: glitch_material is not assigned, terminal spawns without glitch effect"
				)
				return
		_terminal_material = glitch_material.duplicate() as ShaderMaterial
		_terminal_material.set_shader_parameter(&"reveal_enabled", true)
		_terminal_material.set_shader_parameter(&"reveal_center", _terminal_center)
		_terminal_material.set_shader_parameter(&"reveal_width", terminal_glitch_width)
		_set_terminal_radius(0.0)
		var sprite := _find_sprite(node)
		if sprite != null:
				sprite.material = _terminal_material
		else:
				push_warning("TileMapGenerator: no Sprite2D found on the terminal, glitch effect not applied")


func _find_sprite(node: Node) -> Sprite2D:
		if node is Sprite2D:
				return node
		for c in node.get_children():
				var s := _find_sprite(c)
				if s != null:
						return s
		return null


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


func _paint_room(room: GeneratedRoom) -> void:
		for c in room.cells:
				_floor[c] = true
		for c in room.cells:
				if room.obstacles.has(c):
						_paint_floor_no_nav(c)
				else:
						_paint(floor_layer, c, _pick_variant(floor_tiles, 0))
		for c in room.obstacle_paint:
				var job: Array = room.obstacle_paint[c]
				_paint(obstacle_high_layer if job[0] else obstacle_low_layer, c, job[1])
		_refresh_walls(_bounds_of(room.cells).grow(2))


func _paint_floor_no_nav(c: Vector2i) -> void:
		var v := _pick_variant(floor_tiles, 0)
		if v == null or floor_layer == null:
				return
		var atlas: TileSetAtlasSource = null
		if floor_layer.tile_set != null and floor_layer.tile_set.has_source(v.source_id):
				atlas = floor_layer.tile_set.get_source(v.source_id) as TileSetAtlasSource
		if atlas != null and atlas.has_tile(v.atlas_coords) and atlas.has_alternative_tile(v.atlas_coords, FLOOR_NO_NAV_ALTERNATIVE):
				floor_layer.set_cell(_to_cell(c), v.source_id, v.atlas_coords, FLOOR_NO_NAV_ALTERNATIVE)
		else:
				_paint(floor_layer, c, v)

func _clear_room_tiles() -> void:
		_floor.clear()
		_room = null
		for l in [floor_layer, wall_layer, obstacle_low_layer, obstacle_high_layer]:
				if l != null:
						l.clear()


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
								_rng.randi_range(body.position.y, body.end.y - size.y)
						)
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


func _generate_obstacles(room: GeneratedRoom) -> void:
		if obstacle_shapes.is_empty():
				return
		var blocked: Dictionary = {}
		var bounds := _bounds_of(room.cells)
		var r := center_clear_radius
		var center_zone := Rect2i(room.center - Vector2i(r, r), Vector2i(r * 2 + 1, r * 2 + 1))
		_scatter_obstacles(room, blocked, bounds, center_zone, obstacle_high_count_range, true)
		_scatter_obstacles(room, blocked, bounds, center_zone, obstacle_low_count_range, false)


func _scatter_obstacles(
		room: GeneratedRoom,
		blocked: Dictionary,
		bounds: Rect2i,
		center_zone: Rect2i,
		count_range: Vector2i,
		high: bool
) -> void:
		var list: Array[TileVariant] = obstacles_high if high else obstacles_low
		if list.is_empty():
				return
		for _i in _rand_range(count_range):
				for _attempt in 30:
						var shape := _random_shape()
						var size := _shape_size(shape)
						var origin := Vector2i(
								_rng.randi_range(bounds.position.x, maxi(bounds.position.x, bounds.end.x - size.x)),
								_rng.randi_range(bounds.position.y, maxi(bounds.position.y, bounds.end.y - size.y))
						)
						if _can_place_shape(room, shape, origin, blocked, center_zone):
								_place_shape(room, shape, origin, blocked, list, high)
								break


func _can_place_shape(
		room: GeneratedRoom, shape: Array[Vector2i], origin: Vector2i, blocked: Dictionary, center_zone: Rect2i
) -> bool:
		for s in shape:
				var c := origin + s
				if not room.cells.has(c) or blocked.has(c) or center_zone.has_point(c):
						return false
				if not _has_clearance(room.cells, c, obstacle_wall_margin):
						return false
		return true


func _place_shape(
		room: GeneratedRoom,
		shape: Array[Vector2i],
		origin: Vector2i,
		blocked: Dictionary,
		list: Array[TileVariant],
		high: bool
) -> void:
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
				push_error("TileMapGenerator: _paint called with an empty layer")
				return
		if v == null:
				return
		layer.set_cell(_to_cell(c), v.source_id, v.atlas_coords, v.alternative_tile)


func _refresh_glitch_mask() -> void:
		if glitch_material == null or floor_layer == null:
				return
		var layers := [floor_layer, wall_layer, obstacle_low_layer, obstacle_high_layer, interactive_layer]
		var h := _tile_size * 0.5
		var base: Vector2 = floor_layer.map_to_local(Vector2i.ZERO)
		var entries: Array = []
		var lo := Vector2i(1 << 30, 1 << 30)
		var hi := Vector2i(-(1 << 30), -(1 << 30))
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
				_actor_levels.clear()
				_actor_paint_time.clear()
				_actor_fresh.clear()
				_mask_image = null
				_set_both(&"mask_size", Vector2i.ZERO)
				return
		var rect := Rect2i(
				lo - Vector2i(MASK_PAD, MASK_PAD), hi - lo + Vector2i(1 + 2 * MASK_PAD, 1 + 2 * MASK_PAD)
		)
		_mask_rect = rect
		var bytes := PackedByteArray()
		bytes.resize(rect.size.x * rect.size.y * 3)
		for e in entries:
				var q: Vector2i = e[0] - rect.position
				var idx := (q.y * rect.size.x + q.x) * 3
				if e[1] > bytes[idx]:
						bytes[idx] = e[1]
		_mask_image = Image.create_from_data(rect.size.x, rect.size.y, false, Image.FORMAT_RGB8, bytes)
		_mask_texture = null
		_upload_mask()
		_actor_levels.clear()
		_actor_paint_time.clear()
		_set_both(&"mask_size", rect.size)
		_set_both(&"mask_origin", rect.position)


func _upload_mask() -> void:
		var maski_i_size : Vector2i = _mask_image.get_size()
		var maski_f_size := Vector2(maski_i_size.x, maski_i_size.y)
		if _mask_texture != null and _mask_texture.get_size() == maski_f_size:
				_mask_texture.update(_mask_image)
		else:
				_mask_texture = ImageTexture.create_from_image(_mask_image)
				_set_both(&"grid_mask", _mask_texture)


## Отмечает глитч пола под актёром (игроком/врагом/предметом). Вызывать каждый
## кадр, пока актёр жив: тайлы под ним и вокруг глитчат, а за движущимся актёром
## тянется хвост. Затухание считает сам шейдер по фазе покраски в B-канале:
## длительность и форма хвоста — uniform actor_trail_time / actor_trail_curve
## в rain_glitch.gdshader. Скрипт лишь перестаёт обновлять клетки и вычищает
## совсем старые (см. ACTOR_GLITCH_CLEANUP).
func paint_actor_glitch(world: Vector2, strength: float = 1.0) -> void:
		if strength <= 0.0 or _mask_image == null:
				return
		var lat := _world_to_lattice(world)
		var center := Vector2i(roundi(lat.x), roundi(lat.y))
		for blob in ACTOR_BLOB:
				var cell: Vector2i = center + blob[0]
				var weight: float = blob[1]
				var value: float = clampf(strength * weight, 0.0, 1.0)
				_actor_fresh[cell] = maxf(_actor_fresh.get(cell, 0.0), value)


## Пишет клетки, освежённые актёрами в этом кадре: G-канал — сила глитча,
## B-канал — фаза покраски. Само затухание хвоста скрипт не считает — шейдер
## гасит клетки по возрасту (uniform actor_trail_time в rain_glitch.gdshader).
func _flush_actor_glitch() -> void:
		if _actor_fresh.is_empty() or _mask_image == null:
				return
		var phase := _mask_phase_byte()
		for c: Vector2i in _actor_fresh:
				_write_actor_pixel(c, _actor_fresh[c], phase)
				_actor_levels[c] = _actor_fresh[c]
				_actor_paint_time[c] = _mask_time
		_actor_fresh.clear()
		_upload_mask()


## Периодически вычищает клетки, которые давно никто не красил: шейдер их уже
## не показывает (возраст больше actor_trail_time <= 16 < ACTOR_TRAIL_PERIOD),
## но без чистки при заворачивании фазы всплывали бы «фантомные» хвосты.
func _cleanup_actor_glitch() -> void:
		if _actor_levels.is_empty() or _mask_image == null:
				return
		var stale: Array[Vector2i] = []
		for c: Vector2i in _actor_paint_time:
				if _mask_time - _actor_paint_time[c] > ACTOR_GLITCH_CLEANUP:
						stale.append(c)
		if stale.is_empty():
				return
		for c in stale:
				_write_actor_pixel(c, 0.0, 0)
				_actor_levels.erase(c)
				_actor_paint_time.erase(c)
		_upload_mask()


## Фаза покраски, упакованная в байт B-канала: floor(fract(t / PERIOD) * 256).
## Квантуется ВНИЗ, чтобы свежепокрашенная клетка никогда не оказалась
## «в будущем» относительно uniform mask_time (иначе хвост мигал бы).
func _mask_phase_byte() -> int:
		# fract() — функция GLSL; в GDScript ей соответствует fposmod(x, 1.0).
		return clampi(int(floor(fposmod(_mask_time / ACTOR_TRAIL_PERIOD, 1.0) * 256.0)), 0, 255)


func _write_actor_pixel(cell: Vector2i, strength: float, phase_byte: int) -> void:
		var q := cell - _mask_rect.position
		if q.x < 0 or q.y < 0 or q.x >= _mask_rect.size.x or q.y >= _mask_rect.size.y:
				return
		var col := _mask_image.get_pixel(q.x, q.y)
		_mask_image.set_pixel(q.x, q.y, Color(col.r, clampf(strength, 0.0, 1.0), float(phase_byte) / 255.0, 1.0))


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
						pool = list.filter(
								func(v: TileVariant):
										return v.directions != 0 and (v.directions & mask) == mask and _bits(v.directions) == best
						)
		if pool.is_empty():
				pool = list.filter(func(v: TileVariant): return v.directions == 0)
		if pool.is_empty():
				var best_overlap := 0
				for v in list:
						best_overlap = maxi(best_overlap, _bits(v.directions & mask))
				pool = list.filter(func(v: TileVariant): return _bits(v.directions & mask) == best_overlap)
		return _weighted(pool)


func _weighted(pool: Array) -> TileVariant:
		return WeightedPick.pick(pool, func(v: TileVariant): return v.weight, _rng) as TileVariant


func _bits(m: int) -> int:
		return (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1) + ((m >> 3) & 1)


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
						push_error("TileMapGenerator: %s is not assigned" % n)
						ok = false
						continue
				if l.tile_set == null:
						push_error("TileMapGenerator: %s has no TileSet" % n)
						ok = false
				if seen.has(l):
						push_error("TileMapGenerator: %s and %s point to the same layer" % [seen[l], n])
						ok = false
				seen[l] = n
		if glitch_material == null:
				push_warning("TileMapGenerator: glitch_material is not assigned, no glitch animation")
		if center_clear_radius < 2:
				push_warning("TileMapGenerator: center_clear_radius < 2, the 3x3 pad may overlap obstacles")
		ok = _check_variants("floor_tiles", floor_tiles, floor_layer) and ok
		ok = _check_variants("wall_pillars", wall_pillars, wall_layer) and ok
		ok = _check_variants("wall_segments", wall_segments, wall_layer) and ok
		ok = _check_variants("obstacles_low", obstacles_low, obstacle_low_layer) and ok
		ok = _check_variants("obstacles_high", obstacles_high, obstacle_high_layer) and ok
		if trigger_tile == null:
				push_error("TileMapGenerator: trigger_tile is not assigned")
				ok = false
		else:
				ok = _check_variant("trigger_tile", trigger_tile, interactive_layer) and ok
		if terminal_scene == null:
				push_warning("TileMapGenerator: terminal_scene is not assigned, no terminal after clearing the room")
		return ok


func _check_variants(list_name: String, list: Array[TileVariant], layer: TileMapLayer) -> bool:
		if list.is_empty():
				push_warning("TileMapGenerator: %s is empty" % list_name)
				return true
		var ok := true
		for i in list.size():
				if not _check_variant("%s[%d]" % [list_name, i], list[i], layer):
						ok = false
		return ok


func _check_variant(label: String, v: TileVariant, layer: TileMapLayer) -> bool:
		if v == null:
				push_error("TileMapGenerator: %s is empty (null)" % label)
				return false
		if layer == null or layer.tile_set == null:
				return true
		var ts := layer.tile_set
		if not ts.has_source(v.source_id):
				push_error("TileMapGenerator: %s: TileSet has no source_id=%d" % [label, v.source_id])
				return false
		var source := ts.get_source(v.source_id)
		if source is TileSetAtlasSource:
				var atlas := source as TileSetAtlasSource
				if not atlas.has_tile(v.atlas_coords):
						push_error("TileMapGenerator: %s: atlas has no tile %s" % [label, v.atlas_coords])
						return false
				if not atlas.has_alternative_tile(v.atlas_coords, v.alternative_tile):
						push_error(
								(
                                        "TileMapGenerator: %s: tile %s has no alternative_tile=%d"
										% [label, v.atlas_coords, v.alternative_tile]
								)
						)
						return false
		elif source is TileSetScenesCollectionSource:
				var scenes := source as TileSetScenesCollectionSource
				if not scenes.has_scene_tile_id(v.alternative_tile):
						push_error(
								"TileMapGenerator: %s: scene source has no scene with ID=%d" % [label, v.alternative_tile]
						)
						return false
		return true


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


func _rand_range(v: Vector2i) -> int:
		return _rng.randi_range(v.x, v.y)


func _shuffle(arr: Array) -> void:
		for i in range(arr.size() - 1, 0, -1):
				var j := _rng.randi_range(0, i)
				var t = arr[i]
				arr[i] = arr[j]
				arr[j] = t
