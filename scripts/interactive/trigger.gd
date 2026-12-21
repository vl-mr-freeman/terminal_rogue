class_name Trigger extends Node2D

const GROUP := &"trigger_pad"

@export var hold_time := 3.0
@export var release_time := 0.9
@export var inherit_layer_material := true

static var _pad_active := false
static var _hold := 0.0
static var _inside_count := 0
static var _last_tick := -1
static var _hold_time_cache := 3.0

static var pad_active: bool:
	get:
		return _pad_active
	set(value):
		_pad_active = value
		_hold = 0.0

static var progress: float:
	get:
		if _hold_time_cache <= 0.0:
			return 0.0
		return clampf(_hold / _hold_time_cache, 0.0, 1.0)

var _players := {}
var _inside := false
@onready var _area: Area2D = $Area2D


func _ready() -> void:
	add_to_group(GROUP)
	_hold_time_cache = hold_time
	if inherit_layer_material:
		_inherit_material(self)
	if not _area.area_entered.is_connected(_on_area_2d_area_entered):
		_area.area_entered.connect(_on_area_2d_area_entered)
	if not _area.area_exited.is_connected(_on_area_exited):
		_area.area_exited.connect(_on_area_exited)


func _exit_tree() -> void:
	_players.clear()
	_set_inside(false)


func _inherit_material(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).use_parent_material = true
	for c in node.get_children():
		_inherit_material(c)


func _is_player_area(area: Area2D) -> bool:
	var p := area.get_parent()
	return p != null and p.is_in_group(&"Player")


func _on_area_2d_area_entered(area: Area2D) -> void:
	if not _is_player_area(area):
		return
	_players[area.get_instance_id()] = true
	_set_inside(true)


func _on_area_exited(area: Area2D) -> void:
	if not _is_player_area(area):
		return
	_players.erase(area.get_instance_id())
	_set_inside(not _players.is_empty())


func _set_inside(value: bool) -> void:
	if value == _inside:
		return
	_inside = value
	_inside_count += 1 if value else -1
	if _inside_count < 0:
		_inside_count = 0


func _physics_process(delta: float) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _last_tick:
		return
	_last_tick = frame
	if not _pad_active:
		return
	if _inside_count > 0 and hold_time > 0.0:
		_hold += delta
		if _hold >= hold_time:
			_fire()
	elif _hold > 0.0:
		var rate := _hold_time_cache / maxf(release_time, 0.05)
		_hold = maxf(_hold - delta * rate, 0.0)


func _fire() -> void:
	pad_active = false
	GameEvents.emit_battle_requested()
