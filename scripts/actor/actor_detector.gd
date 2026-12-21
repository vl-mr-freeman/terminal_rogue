class_name ActorDetector
extends Area2D

signal nearest_target_changed(target: Node2D)

enum Mode { INTERACTION, OWNER_SIDE, ALLY }

@export var mode := Mode.INTERACTION
@export_flags_2d_physics var ray_cast_collision_mask: int = 1
@export var area_exceptions: Array[Area2D] = []
@export var body_exceptions: Array[CollisionObject2D] = []
@export var group_exceptions: Array[StringName] = []

var targets: Array[Node2D]:
	get:
		var result: Array[Node2D] = []
		for target in _targets:
			# Цель могла быть освобождена между кадрами (не успела
			# выйти из зоны): пропускаем, чтобы не трогать её поля.
			if not is_instance_valid(target):
				_targets.erase(target)
				continue
			if _is_target_acceptable(target):
				result.append(target)
		return result

var nearest_target: Node2D:
	get:
		var nearest: Node2D = null
		var min_distance: float = INF
		for target in targets:
			if target is EnemyDecoyTarget and not nearest is EnemyDecoyTarget:
				nearest = target
				min_distance = global_position.distance_to(target.global_position)
				continue
			if nearest is EnemyDecoyTarget and not target is EnemyDecoyTarget:
				continue
			var distance := global_position.distance_to(target.global_position)
			if distance < min_distance:
				min_distance = distance
				nearest = target
		return nearest

@onready var _ray_cast := RayCast2D.new()
var _observer: ActorHealth

var _targets: Array[Node2D] = []
var _last_nearest: Node2D = null


func _enter_tree() -> void:
	if mode == Mode.OWNER_SIDE:
		_observer = get_parent().get_node_or_null("ActorHealth") as ActorHealth
		if _observer:
			_observer.side_changed.connect(refresh_target)


func _exit_tree() -> void:
	if is_instance_valid(_observer):
		_observer.side_changed.disconnect(refresh_target)
	_observer = null
	for target in _targets:
		if is_instance_valid(target) and target is ActorHealth:
			_stop_watching(target)
	_targets.clear()
	_last_nearest = null


func _ready() -> void:
	_ray_cast.collision_mask = ray_cast_collision_mask
	_ray_cast.target_position = Vector2.ZERO
	_ray_cast.collide_with_areas = true
	for body in body_exceptions:
		_ray_cast.add_exception(body)
	add_child(_ray_cast)
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	refresh_target.call_deferred()


func _physics_process(_delta: float) -> void:
	refresh_target()


func refresh_target() -> void:
	if not is_inside_tree() or not is_node_ready():
		return
	var nearest := nearest_target
	var nearest_valid := nearest != null and is_instance_valid(nearest)
	var last_valid := _last_nearest != null and is_instance_valid(_last_nearest)
	if nearest_valid != last_valid or nearest != _last_nearest:
		_last_nearest = nearest
		nearest_target_changed.emit(nearest)


func _is_target_acceptable(target: Node2D) -> bool:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return false
	if mode != Mode.INTERACTION:
		if mode == Mode.OWNER_SIDE and not is_instance_valid(_observer):
			return false
		var side := ActorHealth.CombatSide.ALLY if mode == Mode.ALLY else _observer.side
		if target is EnemyDecoyTarget:
			if side != ActorHealth.CombatSide.ENEMY or target.is_queued_for_deletion() or target.get_parent().is_queued_for_deletion():
				return false
		elif not target is ActorHealth or target.is_dead() or not target.is_opponent_of(side):
			return false
	_ray_cast.target_position = _ray_cast.to_local(target.global_position)
	_ray_cast.force_raycast_update()
	var hit := _ray_cast.get_collider() as Node
	if hit == null:
		return true
	return _is_own_collider(hit, target)


func _is_own_collider(collider: Node, target: Node2D) -> bool:
	var current := collider
	while current != null:
		if current == target:
			return true
		current = current.get_parent()
	return false


func _is_area_excepted(area: Area2D) -> bool:
	return area in area_exceptions


func _is_any_group_excepted(groups: Array[StringName]) -> bool:
	return groups.any(func(group): return group in group_exceptions)


func _on_area_entered(area: Area2D) -> void:
	if _is_area_excepted(area) or area in _targets:
		return
	if mode != Mode.INTERACTION:
		if area is EnemyDecoyTarget and mode == Mode.OWNER_SIDE and is_instance_valid(_observer) and _observer.is_in_group("Enemy"):
			_targets.append(area)
			return
		if not area is ActorHealth or area == _observer:
			return
		# Союзник может стать противником без повторного входа в зону.
		area.side_changed.connect(refresh_target)
	elif _is_any_group_excepted(area.get_groups()):
		return
	_targets.append(area)


func _on_area_exited(area: Area2D) -> void:
	if area is ActorHealth and area != _observer:
		_stop_watching(area)
	_targets.erase(area)


func _stop_watching(health: ActorHealth) -> void:
	if health.side_changed.is_connected(refresh_target):
		health.side_changed.disconnect(refresh_target)


func _on_body_entered(body: Node2D) -> void:
	if mode != Mode.INTERACTION or _is_any_group_excepted(body.get_groups()):
		return
	_targets.append(body)


func _on_body_exited(body: Node2D) -> void:
	_targets.erase(body)
