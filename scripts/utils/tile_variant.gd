class_name TileVariant extends Resource

@export var source_id := 0
@export var atlas_coords := Vector2i.ZERO
@export var alternative_tile := 0

@export_flags("North", "East", "South", "West") var directions := 0
@export_range(0.0, 100.0, 0.1) var weight := 1.0
