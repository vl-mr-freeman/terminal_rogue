class_name PassiveAbility extends Node

signal passive_changed(passive_id: String, active: bool)

@export_group("Components")
@export var health: ActorHealth
@export var movement: ActorMovement
@export var equipment: ActorEquipment
@export var ability: ActorAbility

@export_group("Balance")
@export_range(0.0, 2.0, 0.01) var fixed_speed_bonus := 0.2
@export_range(0.0, 1.0, 0.01) var vampirism_max_health_ratio := 0.05
@export_range(0.0, 1.0, 0.01) var shield_kill_restore_ratio := 0.08
@export_range(0.0, 1.0, 0.01) var explosion_chance := 0.25
@export_range(0.0, 500.0, 1.0) var explosion_radius := 80.0
@export_range(0.0, 500.0, 1.0) var explosion_enemy_damage := 30.0
@export_range(0.0, 500.0, 1.0) var explosion_player_damage := 10.0
@export_range(0.0, 2.0, 0.01) var missing_health_speed_bonus := 0.4
@export_range(0.0, 2.0, 0.01) var outgoing_damage_bonus := 0.4
@export_range(0.0, 2.0, 0.01) var incoming_damage_bonus := 0.2
@export_range(0.0, 1.0, 0.01) var cooldown_damage_reduction := 0.25

var current_passive_id := ""
var _last_active := false
var _last_id := ""
var _applied_weapons: Array[Weapon] = []


func _ready() -> void:
	health.died.connect(_on_player_died)
	health.killed.connect(on_enemy_killed)
	health.after_take_damage.connect(_on_damage)
	health.after_health_change.connect(_on_health_changed)
	equipment.weapons_changed.connect(_refresh_modifiers)
	ability.phase_changed.connect(_refresh_modifiers)
	_refresh_modifiers()


func apply_passive(passive_id: String) -> bool:
	if health.is_dead() or passive_id not in RewardCatalog.PASSIVE_IDS:
		return false
	current_passive_id = passive_id
	_refresh_modifiers()
	return true


func clear_passive() -> void:
	current_passive_id = ""
	_refresh_modifiers()


func is_effect_active() -> bool:
	if health.is_dead() or current_passive_id.is_empty():
		return false
	if current_passive_id == "07":
		return ability.is_recharging()
	return ability.is_active


func get_outgoing_damage_multiplier() -> float:
	return 1.0 + outgoing_damage_bonus if current_passive_id == "06" and is_effect_active() else 1.0


func get_incoming_damage_multiplier() -> float:
	if current_passive_id == "06" and is_effect_active():
		return 1.0 + incoming_damage_bonus
	if current_passive_id == "07" and is_effect_active():
		return 1.0 - cooldown_damage_reduction
	return 1.0


func on_enemy_killed(enemy: ActorHealth, can_trigger_explosion: bool) -> void:
	if not enemy.is_in_group("Enemy") or not is_effect_active():
		return
	match current_passive_id:
		"02":
			var maximum := health.get_health_max()
			if health.get_health() < maximum:
				health.set_health(health.get_health() + maximum * vampirism_max_health_ratio, maximum)
		"03":
			var shield_max := health.get_protection_max()
			if health.get_protection() < shield_max:
				var depleted := not health.is_protected()
				health.set_protection(health.get_protection() + shield_max * shield_kill_restore_ratio, shield_max)
				if depleted and health.is_protected():
					var shield_effect := get_node_or_null("../ActorEffector (Protection)") as ActorEffector
					if shield_effect:
						shield_effect.appear()
		"04":
			if can_trigger_explosion and randf() < explosion_chance:
				_detonate(enemy)


func _detonate(origin: ActorHealth) -> void:
	var center := origin.global_position
	_show_explosion(center)
	for target in get_tree().get_nodes_in_group("Enemy"):
		if target is ActorHealth and target != origin and target.global_position.distance_to(center) <= explosion_radius:
			target.damage(explosion_enemy_damage, health, 0.0, false)
	if health.global_position.distance_to(center) <= explosion_radius:
		health.damage(explosion_player_damage, null, 1.0, false)


func _show_explosion(center: Vector2) -> void:
	var world := get_tree().current_scene
	var sheet := load("res://assets/sprites/effects/passive_explosion.png") as Texture2D
	if world == null or sheet == null:
		return
	var effect := Sprite2D.new()
	effect.texture = sheet
	effect.hframes = 4
	effect.vframes = 3
	world.add_child(effect)
	effect.global_position = center
	var animation := effect.create_tween()
	for frame in range(1, 12):
		animation.tween_interval(0.03)
		animation.tween_callback(effect.set_frame.bind(frame))
	animation.tween_interval(0.03)
	animation.tween_callback(effect.queue_free)


func _refresh_modifiers() -> void:
	var active := is_effect_active()
	var health_ratio := clampf(health.get_health() / maxf(health.get_health_max(), 0.001), 0.0, 1.0)
	var speed_multiplier := 1.0
	if active and current_passive_id == "01":
		speed_multiplier += fixed_speed_bonus
	elif active and current_passive_id == "05":
		speed_multiplier += missing_health_speed_bonus * (1.0 - health_ratio)
	movement.set_speed_multiplier(speed_multiplier)

	health.outgoing_multiplier = get_outgoing_damage_multiplier()
	health.incoming_multiplier = get_incoming_damage_multiplier()
	var owned_weapons := equipment.get_current_weapons()
	for weapon in _applied_weapons:
		if is_instance_valid(weapon) and not owned_weapons.has(weapon):
			weapon.set_speed_multiplier(1.0)
	_applied_weapons.clear()
	for weapon in owned_weapons:
		weapon.set_speed_multiplier(speed_multiplier)
		_applied_weapons.append(weapon)

	if active != _last_active or current_passive_id != _last_id:
		_last_active = active
		_last_id = current_passive_id
		passive_changed.emit(current_passive_id, active)


func _on_health_changed(_previous: float, _current: float, _maximum: float) -> void:
	_refresh_modifiers()


func _on_damage(_amount: float) -> void:
	if current_passive_id == "05":
		_refresh_modifiers()


func _on_player_died(_source: ActorHealth, _can_trigger_explosion: bool) -> void:
	clear_passive()
