class_name ActiveMakedonian extends ActiveEffect

var _equipment: ActorEquipment


func try_start(actor: ActorMovement) -> bool:
	_equipment = actor.get_node("ActorEquipment") as ActorEquipment
	if _equipment.weapon_count == 0:
		return false
	if _equipment.weapon_count == 1:
		var path := _equipment.weapons[0].scene_file_path
		if path.is_empty():
			return false
		var scene := load(path) as PackedScene
		if not scene:
			return false
		var copy := scene.instantiate() as Weapon
		if not copy:
			return false
		_equipment.temporary_weapon = copy
	_equipment.dual_fire = true
	return true


func finish() -> void:
	if is_instance_valid(_equipment):
		_equipment.dual_fire = false
		_equipment.temporary_weapon = null
