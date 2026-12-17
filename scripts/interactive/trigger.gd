class_name Trigger extends Node2D
## Одна клетка площадки-триггера. Генератор ставит 3×3 таких сцен через TileSet
## (Scenes Collection). Состояние общее для всех клеток (static):
## игрок стоит хотя бы на одной клетке -> идёт один общий таймер удержания.
## Таймер напрямую привязан к глитч-эффекту площадки: как только игрок
## наступил, удержание (и растворение площадки) идёт с первого кадра.
## Если игрок ушёл — таймер плавно откатывается за release_time и площадка
## собирается обратно из глитчей (радиус проявления ведёт TileMapGenerator
## по Trigger.get_progress()). Выстоял hold_time -> один раз эмитится
## battle_requested, площадка деактивируется. Включает её обратно
## генератор: Trigger.set_pad_active(true).

const GROUP := &"trigger_pad"

@export var global_class_events: String = "GameEvents"
@export var global_class_method: String = "battle_requested"
@export var hold_time := 3.0
## За сколько секунд удержание откатывается после ухода игрока
## (площадка за это время полностью собирается обратно из глитчей).
@export var release_time := 0.9
## Брать материал (глитч) у TileMapLayer, на котором стоит сцена-тайл.
@export var inherit_layer_material := true

@onready var _area: Area2D = $Area2D

# ── общее состояние площадки ──
static var _pad_active := false
static var _hold := 0.0
static var _inside_count := 0
static var _last_tick := -1

# ── состояние клетки ──
var _players := {}      # instance_id области игрока -> true
var _inside := false


# ════════════ публичный (статический) API ════════════

static func set_pad_active(value: bool) -> void:
		_pad_active = value
		_hold = 0.0

static func is_pad_active() -> bool:
		return _pad_active

## 0..1 — сколько игрок уже выстоял (для UI / плавного глитча).
## Не привязано к факту «игрок на площадке»: после ухода игрока значение
## плавно тает, пока площадка собирается обратно.
static func get_progress() -> float:
		if hold_time_safe() <= 0.0:
				return 0.0
		return clampf(_hold / hold_time_safe(), 0.0, 1.0)

static var _hold_time_cache := 3.0
static func hold_time_safe() -> float:
		return _hold_time_cache


# ════════════ жизненный цикл ════════════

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


# ════════════ детекция игрока ════════════

func _is_player_area(area: Area2D) -> bool:
		var p := area.get_parent()
		return p != null and p.is_in_group(&"Player")

func _on_area_2d_area_entered(area: Area2D) -> void:
		if not _is_player_area(area):
				return
		_players[area.get_instance_id()] = true
		_set_inside(true)

# Оставлен на случай, если сигнал подключён в редакторе (двойной вызов безопасен).
func _on_area_2d_area_shape_entered(_rid: RID, area: Area2D, _shape_index: int, _local_shape_index: int) -> void:
		_on_area_2d_area_entered(area)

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
		# _hold НЕ сбрасываем: пока игрок стоит, площадка тает вместе с
		# прогрессом; когда игрок ушёл — удержание плавно откатывается
		# в _physics_process, и площадка собирается обратно.


# ════════════ удержание ════════════

func _physics_process(delta: float) -> void:
		# Тик общий: из девяти клеток считает только первая в этом кадре.
		var frame := Engine.get_physics_frames()
		if frame == _last_tick:
				return
		_last_tick = frame

		if not _pad_active:
				return
		if _inside_count > 0 and hold_time > 0.0:
				# Игрок стоит: удержание (и растворение площадки) идёт сразу.
				_hold += delta
				if _hold >= hold_time:
						_fire()
		elif _hold > 0.0:
				# Игрок ушёл: растворение останавливается и плавно разворачивается.
				var rate := hold_time_safe() / maxf(release_time, 0.05)
				_hold = maxf(_hold - delta * rate, 0.0)

func _fire() -> void:
		set_pad_active(false)
		_emit_event()

func _emit_event() -> void:
		if global_class_events.is_empty() or global_class_method.is_empty():
				return
		var bus := get_tree().root.get_node_or_null(NodePath(global_class_events))
		if bus == null:
				push_warning("Trigger: шина '%s' не найдена" % global_class_events)
				return
		bus.emit_signal(global_class_method)
