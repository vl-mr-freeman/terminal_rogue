@tool
## Передаёт шейдеру маску занятости (1 пиксель = 1 клетка ромбовой решётки,
## R8 = строка атласа + 1, 0 = пусто). Не зависит от Tile Layout (Diamond / Stacked / Stacked Offset).
## Обновляется событием _update_cells (игра + редактор), точечно правит изменённые клетки.
extends TileMapLayer

const MAX_LEVELS := 16 # должно совпадать с шейдером
const PAD := 4 # запас вокруг карты, чтобы небольшой рост не пересоздавал текстуру

@export var rain_material: ShaderMaterial:
	set(v):
		rain_material = v
		_request_full()

## Высота вертикального ребра для каждой строки атласа (px): [пол, выступ, стена, ещё выше ...]
## Строка атласа = индекс в массиве. Если значений меньше, чем строк, берётся последнее.
@export var edge_heights := PackedFloat32Array([0.0, 16.0, 30.0, 44.0]):
	set(v):
		edge_heights = v
		_request_full()

## Брать tile_w / tile_h из tile_set.tile_size и cell_h из размера региона атласа
@export var auto_tile_params := false:
	set(v):
		auto_tile_params = v
		_request_full()

## Кнопка: выводит маску в Output (. = пусто, цифра = уровень)
@export var print_mask := false:
	set(v):
		if v:
			_print_mask.call_deferred()
		print_mask = false

var _image: Image
var _texture: ImageTexture
var _rect := Rect2i() # область маски в координатах решётки
var _pending := {} # Vector2i (клетка) -> true
var _full := true
var _flush_queued := false
var _warned := false


func _ready() -> void:
	set_notify_transform(true)
	_request_full()


# Движок вызывает это при ЛЮБОМ изменении клеток или tile_set (игра + редактор)
func _update_cells(coords: Array[Vector2i], forced_cleanup: bool) -> void:
	if forced_cleanup or coords.size() > 512:
		_full = true
	elif not _full:
		for c in coords:
			_pending[c] = true
	_queue_flush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		var mat := _get_mat()
		if mat:
			_push_grid_params(mat)
	elif what == NOTIFICATION_ENTER_TREE:
		_request_full()


func _get_mat() -> ShaderMaterial:
	return rain_material if rain_material else material as ShaderMaterial


func _request_full() -> void:
	_full = true
	if is_inside_tree():
		_queue_flush()


func _queue_flush() -> void:
	if _flush_queued:
		return
	_flush_queued = true
	_flush.call_deferred() # один пересчёт за кадр, сколько бы клеток ни менялось


func _flush() -> void:
	_flush_queued = false
	if not is_inside_tree():
		_full = true
		return
	var mat := _get_mat()
	if mat == null:
		_full = true
		return
	if _full or _texture == null or not _patch():
		_rebuild(mat)
	_push_grid_params(mat)


# ---------- решётка ----------

func _half() -> Vector2:
	var ts := Vector2i(48, 24)
	if tile_set:
		ts = tile_set.tile_size
	return Vector2(ts) * 0.5


## Клетка TileMap -> координаты ромбовой решётки (a, b).
## В Diamond Down совпадает с самой клеткой, в Stacked даёт правильную линейную сетку.
func _lattice(c: Vector2i) -> Vector2i:
	var h := _half()
	var p := map_to_local(c) - map_to_local(Vector2i.ZERO)
	var a := (p.x / h.x + p.y / h.y) * 0.5
	var b := (p.y / h.y - p.x / h.x) * 0.5
	if not _warned and (absf(a - roundf(a)) > 0.1 or absf(b - roundf(b)) > 0.1):
		_warned = true
		push_warning("Glitch mask: шаг сетки не совпадает с tile_set.tile_size (a=%f b=%f). Проверь tile_shape = Isometric и tile_size." % [a, b])
	return Vector2i(roundi(a), roundi(b))


## Уровень клетки: 0 = пусто, иначе строка атласа + 1
func _level(c: Vector2i) -> int:
	if get_cell_source_id(c) < 0:
		return 0
	return clampi(get_cell_atlas_coords(c).y + 1, 1, MAX_LEVELS)


## Точечное обновление. false = клетка вне текущей маски, нужна пересборка.
func _patch() -> bool:
	for c: Vector2i in _pending.keys():
		var l := _lattice(c)
		if not _rect.has_point(l):
			if get_cell_source_id(c) >= 0:
				return false
			continue
		_image.set_pixel(l.x - _rect.position.x, l.y - _rect.position.y, Color8(_level(c), 0, 0))
	_pending.clear()
	_texture.update(_image)
	return true


func _rebuild(mat: ShaderMaterial) -> void:
	_full = false
	_pending.clear()
	var cells := get_used_cells()
	if cells.is_empty():
		_texture = null
		_image = null
		mat.set_shader_parameter("mask_size", Vector2i.ZERO) # эффект выключается
		return

	var lats: Array[Vector2i] = []
	lats.resize(cells.size())
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := Vector2i(- (1 << 30), - (1 << 30))
	for i in cells.size():
		var l := _lattice(cells[i])
		lats[i] = l
		lo = lo.min(l)
		hi = hi.max(l)
	_rect = Rect2i(lo - Vector2i(PAD, PAD), hi - lo + Vector2i(1 + 2 * PAD, 1 + 2 * PAD))

	var bytes := PackedByteArray()
	bytes.resize(_rect.size.x * _rect.size.y) # нули = пусто
	for i in cells.size():
		var p := lats[i] - _rect.position
		bytes[p.y * _rect.size.x + p.x] = _level(cells[i])

	_image = Image.create_from_data(_rect.size.x, _rect.size.y, false, Image.FORMAT_R8, bytes)
	_texture = ImageTexture.create_from_image(_image)
	mat.set_shader_parameter("grid_mask", _texture)
	mat.set_shader_parameter("mask_size", _rect.size)
	mat.set_shader_parameter("mask_origin", _rect.position)


func _push_grid_params(mat: ShaderMaterial) -> void:
	var h := _half()
	# линейный базис ромбовой решётки в мировых координатах (учитывает scale/rotation ноды)
	mat.set_shader_parameter("grid_origin", to_global(map_to_local(Vector2i.ZERO)))
	mat.set_shader_parameter("cell_u", global_transform.basis_xform(Vector2(h.x, h.y)))
	mat.set_shader_parameter("cell_v", global_transform.basis_xform(Vector2(-h.x, h.y)))

	var hs := PackedFloat32Array()
	hs.resize(MAX_LEVELS)
	var n := edge_heights.size()
	for i in MAX_LEVELS:
		hs[i] = edge_heights[mini(i, n - 1)] if n > 0 else 0.0
	mat.set_shader_parameter("edge_heights", hs)

	if auto_tile_params and tile_set:
		mat.set_shader_parameter("tile_w", float(tile_set.tile_size.x))
		mat.set_shader_parameter("tile_h", float(tile_set.tile_size.y))
		for i in tile_set.get_source_count():
			var src := tile_set.get_source(tile_set.get_source_id(i)) as TileSetAtlasSource
			if src:
				mat.set_shader_parameter("cell_h", float(src.texture_region_size.y))
				break


func _print_mask() -> void:
	if _image == null:
		print("MASK: пусто")
		return
	print("MASK rect=", _rect)
	for y in _rect.size.y:
		var line := ""
		for x in _rect.size.x:
			var l := int(_image.get_pixel(x, y).r * 255.0 + 0.5)
			line += "." if l == 0 else String.num_int64(l, 16)
		print(line)
