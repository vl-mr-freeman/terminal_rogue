class_name ActiveConversion extends ActiveEffect

@export var scan_sheet: Texture2D
var _scan: AbilityVfx
var _target: ActorHealth
var _sprite: AnimatedSprite2D
var _original_frames: SpriteFrames


func try_start(actor: ActorMovement) -> bool:
	var enemies := ActorHealth.opponents_of_player(actor)
	if enemies.size() < 2:
		return false
	var nearest := INF
	for enemy in enemies:
		var distance := actor.global_position.distance_squared_to(enemy.global_position)
		if distance < nearest:
			nearest = distance
			_target = enemy
	_target.converted = true
	_sprite = _target.get_node_or_null("../AnimatedSprite2D") as AnimatedSprite2D
	if _sprite:
		_original_frames = _sprite.sprite_frames
		_sprite.sprite_frames = _white_frames(_original_frames)
	_target.tree_exiting.connect(_on_target_exiting)
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	_scan = AbilityVfx.play(_target.get_parent() as Node2D, scan_sheet, Vector2i(4, 3), 0.035)
	return true


# Меняем палитру только у копии атласа. Материал появления и попаданий остаётся на месте.
func _white_frames(original: SpriteFrames) -> SpriteFrames:
	var frames := original.duplicate(true) as SpriteFrames
	var atlases := {}
	for animation in frames.get_animation_names():
		for index in frames.get_frame_count(animation):
			var frame := frames.get_frame_texture(animation, index) as AtlasTexture
			if not frame or not frame.atlas or frame.atlas is ImageTexture:
				continue
			var source := frame.atlas
			if not atlases.has(source):
				var image := source.get_image()
				image.adjust_bcs(1.65, 1.0, 0.0)
				atlases[source] = ImageTexture.create_from_image(image)
			frame.atlas = atlases[source]
	return frames


func _on_enemy_killed(_by_ally: bool) -> void:
	if not is_instance_valid(_target) or _target.is_dead() or ActorHealth.opponents_of_player(_target).is_empty():
		finish_requested.emit()


func _on_target_exiting() -> void:
	finish_requested.emit()


func finish() -> void:
	if is_instance_valid(_scan):
		_scan.stop()
	_scan = null
	if is_instance_valid(_sprite) and _original_frames:
		_sprite.sprite_frames = _original_frames
	_sprite = null
	_original_frames = null
	if GameEvents.enemy_killed.is_connected(_on_enemy_killed):
		GameEvents.enemy_killed.disconnect(_on_enemy_killed)
	if is_instance_valid(_target):
		_target.tree_exiting.disconnect(_on_target_exiting)
		_target.converted = false
	_target = null
