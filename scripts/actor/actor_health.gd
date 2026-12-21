class_name ActorHealth
extends Area2D

enum CombatSide { UNKNOWN, PLAYER, ALLY, ENEMY }

signal side_changed

var converted := false:
		set(value):
				if converted == value:
						return
				var previous := side
				converted = value
				if previous != side:
						side_changed.emit()
var killed_by_ally := false
var side: CombatSide:
		get:
				if converted:
						return CombatSide.ALLY
				if is_in_group("Player"):
						return CombatSide.PLAYER
				if is_in_group("Enemy"):
						return CombatSide.ENEMY
				return CombatSide.UNKNOWN


func is_opponent_of(other: CombatSide) -> bool:
		return side != CombatSide.UNKNOWN and other != CombatSide.UNKNOWN and (side == CombatSide.ENEMY) != (other == CombatSide.ENEMY)


func can_be_hit_by(shooter: CombatSide) -> bool:
		# Ограничение дружественного огня относится к игроку и его союзникам.
		if shooter == CombatSide.PLAYER or shooter == CombatSide.ALLY:
				return side == CombatSide.UNKNOWN or is_opponent_of(shooter)
		return true


static func opponents_of_player(actor: Node2D) -> Array[ActorHealth]:
		var result: Array[ActorHealth] = []
		var world := actor.get_tree().current_scene
		for node in actor.get_tree().get_nodes_in_group("Enemy"):
				if not node is ActorHealth or not world or not world.is_ancestor_of(node):
						continue
				if node.is_queued_for_deletion() or node.get_parent().is_queued_for_deletion():
						continue
				if not node.is_dead() and node.is_opponent_of(CombatSide.PLAYER):
						result.append(node)
		return result

signal damaged(amount: float, protection_absorbed: float)

signal healed(health_amount: float, protection_amount: float)

signal health_changed(current: float, max_value: float)

signal protection_changed(current: float, max_value: float)

signal died(source: ActorHealth, allow_chain: bool)

signal killed(target: ActorHealth, allow_chain: bool)

@export_range(0.0, 1000.0, 1.0) var health_max: float = 100.0:
		get: return _health_max
		set(value): _set_health_max(value)

@export_range(0.0, 1000.0, 1.0) var protection_max: float = 100.0:
		get: return _protection_max
		set(value): _set_protection_max(value)

var health: float:
		get: return _health_current
		set(value): _set_health(value)

var protection: float:
		get: return _protection_current
		set(value): _set_protection(value)

var _outgoing_multiplier := 1.0
var _incoming_multiplier := 1.0
var _health_max := 100.0
var _protection_max := 100.0
var _health_current := 0.0
var _protection_current := 0.0

static func resolve(node: Node) -> ActorHealth:
		if node is ActorHealth:
				return node as ActorHealth
		if node == null:
				return null
		if node.has_node("ActorHealth"):
				return node.get_node("ActorHealth") as ActorHealth
		var parent := node.get_parent()
		if parent != null and parent.has_node("ActorHealth"):
				return parent.get_node("ActorHealth") as ActorHealth
		return null

func _ready() -> void:
		_health_current = _health_max
		_protection_current = _protection_max
		health_changed.emit(_health_current, _health_max)
		protection_changed.emit(_protection_current, _protection_max)

func damage(amount: float, source: ActorHealth = null, minimum_hp := 0.0, allow_chain := true, armor_pierce := 0.0, shot_side := CombatSide.UNKNOWN) -> void:
		if is_dead():
				return
		if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
				source = null
		if shot_side == CombatSide.UNKNOWN and source:
				shot_side = source.side
		if source != self and not can_be_hit_by(shot_side):
				return
		if source:
				amount *= source.get_outgoing_multiplier()
		amount *= _incoming_multiplier
		var previous_health := _health_current
		var previous_protection := _protection_current
		var absorbed: float = minf(amount * (1.0 - clampf(armor_pierce, 0.0, 1.0)), _protection_current)
		_protection_current -= absorbed
		_health_current = maxf(minf(minimum_hp, _health_current), _health_current - (amount - absorbed))
		if previous_health != _health_current:
				health_changed.emit(_health_current, _health_max)
		if previous_protection != _protection_current:
				protection_changed.emit(_protection_current, _protection_max)
		damaged.emit(amount, absorbed)
		if is_dead():
				killed_by_ally = shot_side == CombatSide.ALLY
				died.emit(source, allow_chain)
				if is_instance_valid(source):
						source.killed.emit(self, allow_chain)

func heal(health_amount: float, protection_amount: float = 0.0) -> void:
		if health_amount <= 0.0 and protection_amount <= 0.0:
				return
		var previous_health := _health_current
		var previous_protection := _protection_current
		_health_current = minf(_health_max, _health_current + health_amount)
		_protection_current = minf(_protection_max, _protection_current + protection_amount)
		var health_gain := _health_current - previous_health
		var protection_gain := _protection_current - previous_protection
		if health_gain > 0.0:
				health_changed.emit(_health_current, _health_max)
		if protection_gain > 0.0:
				protection_changed.emit(_protection_current, _protection_max)
		if health_gain > 0.0 or protection_gain > 0.0:
				healed.emit(health_gain, protection_gain)

func is_dead() -> bool:
		return _health_current <= 0.0

func is_protected() -> bool:
		return _protection_current > 0.0

func restore_health() -> void:
		health = _health_max

func restore_protection() -> void:
		protection = _protection_max

func get_outgoing_multiplier() -> float:
		return _outgoing_multiplier

func set_outgoing_multiplier(value: float) -> void:
		_outgoing_multiplier = value

func set_incoming_multiplier(value: float) -> void:
		_incoming_multiplier = value

func get_incoming_multiplier() -> float:
		return _incoming_multiplier

func _set_health_max(value: float) -> void:
		_health_max = maxf(value, 0.0)
		if is_inside_tree():
				_health_current = clampf(_health_current, 0.0, _health_max)
				health_changed.emit(_health_current, _health_max)

func _set_protection_max(value: float) -> void:
		_protection_max = maxf(value, 0.0)
		if is_inside_tree():
				_protection_current = clampf(_protection_current, 0.0, _protection_max)
				protection_changed.emit(_protection_current, _protection_max)

func _set_health(value: float) -> void:
		var previous := _health_current
		_health_current = clampf(value, 0.0, _health_max)
		if is_inside_tree() and not is_equal_approx(previous, _health_current):
				health_changed.emit(_health_current, _health_max)

func _set_protection(value: float) -> void:
		var previous := _protection_current
		_protection_current = clampf(value, 0.0, _protection_max)
		if is_inside_tree() and not is_equal_approx(previous, _protection_current):
				protection_changed.emit(_protection_current, _protection_max)
