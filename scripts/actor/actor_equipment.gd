class_name ActorEquipment extends Node

signal weapons_changed(active_weapons: Array[Weapon])

@export_range(0, 10, 1) var max_weapons := 2
@export var pickup_points: Array[Node2D]

var _weapons: Array[Weapon] = []
var _current_weapons: Array[int] = []
var _dual_fire := false
var _temporary_weapon: Weapon

var weapons: Array[Weapon]:
	get:
		return _weapons

var current_weapons: Array[Weapon]:
	get:
		var result: Array[Weapon] = []
		for i in _current_weapons:
			if i < _weapons.size():
				result.append(_weapons[i])
		if _dual_fire and is_instance_valid(_temporary_weapon):
			result.append(_temporary_weapon)
		return result

var weapon_count: int:
	get:
		return _weapons.size()

var dual_fire := false:
	get:
		return _dual_fire
	set(value):
		if _dual_fire == value:
			return
		_dual_fire = value
		_select_latest()
		_refresh()

var temporary_weapon: Weapon:
	get:
		return _temporary_weapon
	set(value):
		if is_instance_valid(_temporary_weapon):
			_temporary_weapon.hide()
			_temporary_weapon.queue_free()
		_temporary_weapon = value
		if not is_instance_valid(value):
			return
		_mount(value, _last_point())
		value.visible = _dual_fire


func _ready() -> void:
	assert(not pickup_points.is_empty(), "ActorEquipment: pickup_points are not assigned in the editor")
	weapons_changed.emit(current_weapons)


func cycle_weapon() -> void:
	if _dual_fire or _weapons.size() < 2 or _current_weapons.is_empty():
		return
	_current_weapons = [(_current_weapons[0] + 1) % _weapons.size()]
	_refresh()


func pickup_weapon(weapon: Weapon) -> void:
	if weapon == null or max_weapons <= 0 or _weapons.has(weapon):
		return
	if _weapons.size() >= max_weapons:
		_discard_oldest()
	_mount(weapon, pickup_points[0])
	_weapons.append(weapon)
	if _weapons.size() >= 2:
		temporary_weapon = null
	_select_latest()
	_refresh()


func replace_weapon(old_weapon: Weapon, new_weapon: Weapon) -> bool:
	if old_weapon == null or new_weapon == null or not _weapons.has(old_weapon):
		return false
	var index := _weapons.find(old_weapon)
	_weapons[index] = new_weapon
	_select_replaced(index)
	_mount(new_weapon, pickup_points[0])
	old_weapon.queue_free()
	_refresh()
	return true


func clear_weapons() -> void:
	for weapon in _weapons:
		if is_instance_valid(weapon):
			weapon.queue_free()
	_weapons.clear()
	_current_weapons.clear()
	temporary_weapon = null
	_refresh()


func _select_latest() -> void:
	_current_weapons.clear()
	if _weapons.is_empty():
		return
	var active := _active_count()
	for i in range(maxi(_weapons.size() - active, 0), _weapons.size()):
		_current_weapons.append(i)


func _select_replaced(index: int) -> void:
	if _dual_fire:
		if _current_weapons.has(index):
			return
		_current_weapons.append(index)
		while _current_weapons.size() > _active_count():
			_current_weapons.pop_front()
		return
	_current_weapons = [index]


func _active_count() -> int:
	return mini(max_weapons, pickup_points.size()) if _dual_fire else 1


func _refresh() -> void:
	_update_visibility()
	weapons_changed.emit(current_weapons)


func _update_visibility() -> void:
	for i in range(_weapons.size()):
		var weapon := _weapons[i]
		var slot := _current_weapons.find(i)
		weapon.visible = slot >= 0
		if slot >= 0:
			_mount(weapon, _point_for_slot(slot))
	if is_instance_valid(_temporary_weapon):
		_temporary_weapon.visible = _dual_fire
		_mount(_temporary_weapon, _last_point())


func _point_for_slot(slot: int) -> Node2D:
	return pickup_points[mini(slot, pickup_points.size() - 1)]


func _last_point() -> Node2D:
	return pickup_points[pickup_points.size() - 1]


func _mount(weapon: Weapon, point: Node2D) -> void:
	if weapon.get_parent() != point:
		if weapon.get_parent() != null:
			weapon.get_parent().remove_child(weapon)
		point.add_child(weapon)
	weapon.transform = Transform2D.IDENTITY


func _discard_oldest() -> void:
	if _weapons.is_empty():
		return
	_weapons[0].queue_free()
	_weapons.remove_at(0)
	var shifted: Array[int] = []
	for i in _current_weapons:
		if i > 0:
			shifted.append(i - 1)
	_current_weapons = shifted
