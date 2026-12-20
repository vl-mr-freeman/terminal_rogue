class_name Terminal extends Node2D
## Терминал — интерактивный объект: коллайдер на слое interact (Area2D)
## плюс САМА ВНУТРЕННЯЯ ЛОГИКА (таблица лута, рулетка, замена предмета-ставки).
##
## Обнаружением занимается ТОЛЬКО InteractDetector игрока: радиусы, стены и
## «подошёл ли игрок» живут там. Детектор по duck typing вызывает у терминала:
##   set_highlight(enabled) — включить/выключить контур (терминал — ближайшая
##                            интерактивность);
##   interact()             — нажата кнопка взаимодействия.
## Никаких проверок игрока, расстояний и лучей здесь нет и быть не должно.

const GROUP := &"terminal"

@export var loot_table: Array[TerminalLootEntry] = []

## Дубликат спрайта под основным: на нём шейдер outline, включается детектором
## игрока, когда терминал — ближайшая интерактивность.
@onready var _outline_sprite: Sprite2D = $"Sprite2D (Terminal)/Sprite2D (Outline)"

var _granting := false
var _entries: Array[TerminalLootEntry] = []
## Приз последней прокрутки (выдаётся персонажу при claim_replacement).
var _selected: TerminalLootEntry


func _ready() -> void:
	add_to_group(GROUP)
	_entries.assign(loot_table)


# ════════════════════════════════════════════════════════════════════
#  ВЗАИМОДЕЙСТВИЕ (вызывает InteractDetector игрока)
# ════════════════════════════════════════════════════════════════════

## Контур взаимодействия. Включает/выключает детектор игрока.
func set_highlight(enabled: bool) -> void:
	if _outline_sprite != null:
		_outline_sprite.visible = enabled


## Нажата кнопка взаимодействия: открываем меню терминала.
func interact() -> void:
	if _granting:
		return
	# Пока открыто меню (мир на паузе) контур погашен; после закрытия
	# детектор включит его снова, если игрок всё ещё рядом.
	set_highlight(false)
	var menu := get_tree().get_first_node_in_group("TerminalMenu") as TerminalMenu
	if menu:
		menu.open_for_terminal(self)


# ════════════════════════════════════════════════════════════════════
#  ПУЛ ПРЕДМЕТОВ И ЕН (рулетка)
# ════════════════════════════════════════════════════════════════════

## Пул для рулетки: строго одна категория — выпасть может только предмет
## из той же группы, что и предмет-ставка. Весов категорий больше нет:
## группу выбирает сам игрок своей ставкой, остаются только веса предметов.
func entries_for_category(category: TerminalLootEntry.Category) -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	for entry in _entries:
		if entry == null or entry.category != category:
			continue
		if entry.is_available():
			result.append(entry)
	return result


## Предметы персонажа в виде записей лута (без повторов): уникальные стволы,
## текущая пассивка и активная способность.
func get_inventory_entries() -> Array[TerminalLootEntry]:
	var result: Array[TerminalLootEntry] = []
	var player := _find_player()
	if player == null:
		return result

	var owned_weapon_paths := {}
	var equipment := _player_equipment(player)
	if equipment != null:
		for weapon in equipment.get_weapons():
			if is_instance_valid(weapon):
				owned_weapon_paths[weapon.scene_path] = true

	var passive := _passive()
	var passive_id: String = passive.current_passive_id if passive != null else ""
	var has_ability := player.get_node_or_null("ActorAbility") != null

	var seen := {}
	for entry in _entries:
		if entry == null or seen.has(entry.reward_id):
			continue
		var owned := false
		match entry.category:
			TerminalLootEntry.Category.WEAPON:
				owned = entry.scene != null and owned_weapon_paths.has(entry.scene.resource_path)
			TerminalLootEntry.Category.PASSIVE:
				owned = not passive_id.is_empty() and entry.reward_id == passive_id
			TerminalLootEntry.Category.ACTIVE:
				owned = has_ability
		if owned:
			seen[entry.reward_id] = true
			result.append(entry)
	return result


## Приз выбирается в момент нажатия Play: строго из группы ставки, предметы
## взвешиваются своим item_weight (весов категорий и редкостей больше нет).
## bet — предмет-ставка: он исключается из пула, чтобы не выпадал дубликат
## того, что игрок только что положил. Исключение — категория ACTIVE: приз
## там свежий заряд способности (предмета-дубликата не существует), а её
## единственная запись и есть ставка.
func roll_offer(category: TerminalLootEntry.Category, bet: TerminalLootEntry = null) -> TerminalLootEntry:
	if _granting:
		return null
	var pool := entries_for_category(category)
	if bet != null and category != TerminalLootEntry.Category.ACTIVE:
		var without_bet: Array[TerminalLootEntry] = []
		for entry in pool:
			if entry.reward_id == bet.reward_id:
				continue
			without_bet.append(entry)
		pool = without_bet
	# Приз фиксируется сразу: claim_replacement выдаёт его персонажу.
	_selected = _choose_weighted(pool)
	return _selected


## Взвешенный выбор предмета по item_weight (равномерный, если веса не заданы).
func _choose_weighted(pool: Array[TerminalLootEntry]) -> TerminalLootEntry:
	var weights := PackedFloat32Array()
	var total := 0.0
	for entry in pool:
		var weight := entry.item_weight if is_finite(entry.item_weight) and entry.item_weight > 0.0 else 1.0
		weights.append(weight)
		total += weight
	if total <= 0.0:
		return null
	var roll := randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll < 0.0:
			return pool[i]
	return pool[weights.size() - 1]


func current_offer() -> TerminalLootEntry:
	return _selected


# ════════════════════════════════════════════════════════════════════
#  ЗАМЕНА ПРЕДМЕТА-СТАВКИ ВЫПАВШИМ
# ════════════════════════════════════════════════════════════════════

## Предмет-ставка заменяется выпавшим сразу и у персонажа: оружие — ствол
## на ствол, пассивка — на пассивку, активная способность — свежий заряд.
func claim_replacement(entry: TerminalLootEntry) -> bool:
	if _granting or entry == null or entry != _selected:
		return false
	_granting = true
	var granted := _replace_on_player(entry)
	_granting = false
	return granted


func _replace_on_player(entry: TerminalLootEntry) -> bool:
	match entry.category:
		TerminalLootEntry.Category.PASSIVE:
			return _replace_passive(entry)
		TerminalLootEntry.Category.ACTIVE:
			return _refresh_active()
		_:
			return _replace_weapon(entry)


func _replace_passive(entry: TerminalLootEntry) -> bool:
	var passive := _passive()
	if passive == null:
		return false
	return passive.apply_passive(entry.reward_id)


func _refresh_active() -> bool:
	var player := _find_player()
	if player == null:
		return false
	var ability := player.get_node_or_null("ActorAbility") as ActorAbility
	if ability == null:
		return false
	ability.refill()
	return true


func _replace_weapon(entry: TerminalLootEntry) -> bool:
	if entry.scene == null:
		return false
	var player := _find_player()
	if player == null or _player_health(player).is_dead():
		return false
	var equipment := _player_equipment(player)
	if equipment == null:
		return false
	# Уникальный предмет-ставка: если таких стволов несколько, заменяем
	# самый свежий (активный) из них.
	var target: Weapon = null
	var weapons := equipment.get_weapons()
	for i in range(weapons.size() - 1, -1, -1):
		var weapon := weapons[i]
		if is_instance_valid(weapon) and weapon.scene_path == entry.scene.resource_path:
			target = weapon
			break
	if target == null:
		return false
	var weapon_node := entry.scene.instantiate() as Weapon
	if weapon_node == null:
		return false
	get_tree().current_scene.add_child(weapon_node)
	if not equipment.replace_weapon(target, weapon_node):
		weapon_node.queue_free()
		return false
	print("DEBUG")
	return true


# ════════════════════════════════════════════════════════════════════
#  КОМПОНЕНТЫ СЦЕНЫ ИГРОКА
# ════════════════════════════════════════════════════════════════════

func _find_player() -> Node2D:
	# Корень сцены игрока — CharacterBody2D с ActorMovement (группа Player).
	for node in get_tree().get_nodes_in_group("Player"):
		if node is CharacterBody2D and not node.is_queued_for_deletion():
			return node
	return null


func _player_health(player: Node2D) -> ActorHealth:
	return player.get_node("ActorHealth") as ActorHealth


func _player_equipment(player: Node2D) -> ActorEquipment:
	return player.get_node("ActorEquipment") as ActorEquipment


func _passive() -> PassiveAbility:
	var player := _find_player()
	return player.get_node_or_null("PassiveAbility") as PassiveAbility if player else null
