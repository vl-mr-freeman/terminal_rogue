class_name ActiveSummon extends ActiveEffect

# Высота сканирующей линии в координатах кадра 48×48.
const REVEAL_TOP := [36, 34, 31, 29, 27, 25, 22, 20, 18, 16, 14, 0]

@export var robot_scene: PackedScene
@export var fallback_weapon: PackedScene
@export var boot_sheet: Texture2D
var _boot: AbilityVfx
var _robot: AllyRobot


func try_start(actor: ActorMovement) -> bool:
	var weapon_path := ""
	var nearest := INF
	var enemies := ActorHealth.opponents_of_player(actor)
	for enemy in enemies:
		var equipment := enemy.get_node_or_null("../ActorEquipment") as ActorEquipment
		if not equipment:
			continue
		var distance := actor.global_position.distance_squared_to(enemy.global_position)
		if distance >= nearest:
			continue
		for weapon in equipment.current_weapons:
			if is_instance_valid(weapon) and not weapon.scene_file_path.is_empty():
				weapon_path = weapon.scene_file_path
				nearest = distance
				break
	var scene := fallback_weapon
	if not enemies.is_empty():
		if weapon_path.is_empty():
			return false
		scene = load(weapon_path) as PackedScene
	if not robot_scene or not scene:
		return false
	var body := robot_scene.instantiate()
	var weapon := scene.instantiate()
	if not body is AllyRobot or not weapon is Weapon:
		if body:
			body.free()
		if weapon:
			weapon.free()
		return false
	_robot = body
	get_tree().current_scene.add_child(_robot)
	_robot.setup(actor, weapon)
	_boot = AbilityVfx.play(_robot, boot_sheet, Vector2i(4, 3), 0.035)
	var body_sprite := _robot.get_node_or_null("Sprite2D") as Sprite2D
	if _boot and body_sprite and body_sprite.texture:
		_boot.frame_changed.connect(_reveal.bind(body_sprite))
		_reveal(body_sprite)
	return true


func _reveal(sprite: Sprite2D) -> void:
	var size := sprite.texture.get_size()
	var cut: int = REVEAL_TOP[_boot.frame]
	sprite.region_enabled = cut > 0.0
	sprite.region_rect = Rect2(0, cut, size.x, size.y - cut)
	sprite.offset.y = cut * 0.5


func finish() -> void:
	if is_instance_valid(_boot):
		_boot.stop()
	_boot = null
	if is_instance_valid(_robot):
		_robot.set_physics_process(false)
		_robot.hide()
		_robot.queue_free()
	_robot = null
