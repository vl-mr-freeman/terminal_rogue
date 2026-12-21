class_name AbilityVfx extends Sprite2D

var _elapsed := 0.0
var _frame_seconds: float
var _loop: bool


static func play(anchor: Node2D, sheet: Texture2D, grid: Vector2i, frame_seconds: float,
		loop := false, delay := 0.0) -> AbilityVfx:
	if not sheet or not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return null
	var visual := AbilityVfx.new()
	visual.texture = sheet
	visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual.hframes = grid.x
	visual.vframes = grid.y
	visual.z_index = 2
	visual.process_mode = Node.PROCESS_MODE_PAUSABLE
	visual._frame_seconds = frame_seconds
	visual._loop = loop
	visual._elapsed = -delay
	visual.visible = delay <= 0.0
	var body := anchor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if body:
		visual.position = body.position + body.offset
	anchor.add_child(visual)
	return visual


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.0:
		return
	var index := floori(_elapsed / _frame_seconds)
	var count := hframes * vframes
	if not _loop and index >= count:
		frame = count - 1
		stop()
		return
	frame = index % count
	show()


func stop() -> void:
	set_process(false)
	hide()
	queue_free()
