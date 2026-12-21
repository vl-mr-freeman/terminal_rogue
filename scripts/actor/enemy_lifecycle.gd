class_name EnemyLifecycle
extends Node

signal materialized

signal vanishing

@export_group("Death")
@export var heal_scene: PackedScene
@export_range(0.0, 1.0, 0.01) var heal_drop_chance := 0.1
var _dying := false
var _weapon_fades: Array[Tween] = []
@onready var _sprite: GlitchEffector = $"../AnimatedSprite2D"


func _ready() -> void:
	assert(_sprite != null, "EnemyLifecycle requires a GlitchEffector sibling node")
	var tween: Tween = _sprite.appear()
	if tween:
		await tween.finished
	materialized.emit()


func on_died(_source: ActorHealth, _allow_chain: bool) -> void:
	if _dying:
		return
	_dying = true
	var health := get_node("../ActorHealth") as ActorHealth
	GameEvents.emit_enemy_killed(health.killed_by_ally)
	vanishing.emit()
	if heal_scene and randf() < heal_drop_chance:
		var heal := heal_scene.instantiate()
		get_tree().current_scene.add_child.call_deferred(heal)
		heal.global_position = get_parent().global_position
	_disable_hitbox()
	_freeze_and_vanish_weapon()
	var tween: Tween = _sprite.disappear()
	if tween:
		await tween.finished
	get_parent().queue_free()


const WEAPON_VANISH_DURATION := 1.0


func _disable_hitbox() -> void:
	var health := get_node_or_null("../ActorHealth") as ActorHealth
	if health == null:
		return
	health.set_deferred(&"collision_layer", 0)
	health.set_deferred(&"monitorable", false)
	health.set_deferred(&"monitoring", false)


func _freeze_and_vanish_weapon() -> void:
	var aimer := get_node_or_null("../ActorAimer") as ActorAimer
	if aimer:
		aimer.set_physics_process(false)
	var equipment := get_node_or_null("../ActorEquipment") as ActorEquipment
	if equipment == null:
		return
	var body_material := _sprite.material as ShaderMaterial
	for weapon in equipment.current_weapons:
		if is_instance_valid(weapon):
			_vanish_weapon(weapon, body_material)


func _vanish_weapon(weapon: Node2D, body_material: ShaderMaterial) -> void:
	var material: ShaderMaterial = body_material.duplicate() as ShaderMaterial if body_material != null else null
	var canvas_items: Array[CanvasItem] = []
	_collect_canvas_items(weapon, canvas_items)
	var tween := create_tween()
	tween.set_speed_scale(ActiveSlowTime.actor_rate(get_parent()))
	_weapon_fades.append(tween)
	if material:
		material.set_shader_parameter(&"materialize", 1.0)
		for item in canvas_items:
			item.material = material
		tween.tween_method(_set_weapon_materialize.bind(material), 1.0, 0.0, WEAPON_VANISH_DURATION)
	else:
		tween.tween_property(weapon, "modulate:a", 0.0, WEAPON_VANISH_DURATION)
	tween.tween_callback(weapon.hide)


func _process(_delta: float) -> void:
	if not _dying:
		return
	for tween in _weapon_fades:
		if tween.is_valid():
			tween.set_speed_scale(ActiveSlowTime.actor_rate(get_parent()))


func _set_weapon_materialize(value: float, material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"materialize", value)


func _collect_canvas_items(node: Node, result: Array[CanvasItem]) -> void:
	if node is CanvasItem:
		result.append(node as CanvasItem)
	for child in node.get_children():
		_collect_canvas_items(child, result)
