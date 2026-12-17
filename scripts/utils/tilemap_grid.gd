@tool
extends TileMapLayer
## Пушит параметры сетки и высоты рёбер в общий шейдер rain_glitch.
##
## Маска занятости теперь ЕДИНАЯ на все слои: её строит TilemapGenerator
## (_refresh_glitch_mask) из клеток всех слоёв и сам кладёт в общий
## ShaderMaterial. Поэтому здесь маски больше нет — слои только сообщают
## шейдеру геометрию сетки (grid_origin, cell_u/cell_v) и высоты рёбер.

const MAX_LEVELS := 16

@export var rain_material: ShaderMaterial:
	set(v):
		rain_material = v
		_push_params()

@export var edge_heights := PackedFloat32Array([0.0, 16.0, 30.0, 44.0]):
	set(v):
		edge_heights = v
		_push_params()

@export var auto_tile_params := false:
	set(v):
		auto_tile_params = v
		_push_params()

func _ready() -> void:
	set_notify_transform(true)
	_push_params()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_push_params()

func _get_mat() -> ShaderMaterial:
	return rain_material if rain_material else material as ShaderMaterial

func _push_params() -> void:
	var mat := _get_mat()
	if mat == null or not is_inside_tree():
		return
	var h := _half()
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

func _half() -> Vector2:
	var ts := Vector2i(48, 24)
	if tile_set:
		ts = tile_set.tile_size
	return Vector2(ts) * 0.5
