class_name ActorEquipment extends Node2D

## Состав или активный выбор оружия изменились (выдача в терминале,
## переключение, двойной ствол). Payload — текущие активные стволы.
signal weapons_changed(active_weapons: Array[Weapon])

@export_range(0, 10, 1) var max_weapons := 2
@export var pickup_marker_front: Marker2D
@export var pickup_marker_back: Marker2D

var _weapons: Array[Weapon] = []
var _current_weapons: Array[int] = []
var _dual_fire := false
var _temporary_weapon: Weapon


func _ready() -> void:
				# Первичная синхронизация: подписчики сцены (WeaponControl и др.) получают
				# стартовый состав стволов сразу, не дожидаясь первой выдачи.
				weapons_changed.emit(get_current_weapons())


## Реакция на «взаимодействие» (кнопка equip у игрока). Терминалы и прочие
## интерактивности ловит InteractDetector (сосед по сцене актёра): он сам
## знает ближайшую цель и вызывает у неё interact(). Здесь остаётся только
## переключение стволов, если рядом нет ни одной интерактивности.
func handle_interact_pressed() -> void:
				var detector := get_parent().get_node_or_null("Interactive Detector") as InteractDetector
				if detector != null and detector.try_interact():
								return
				var ability := get_parent().get_node_or_null("ActorAbility") as ActorAbility
				if weapon_count() > 1 and (ability == null or not ability.is_dual_fire_active()):
								switch_to_next_weapon()


func set_dual_fire(enabled: bool) -> void:
								_dual_fire = enabled
								_select_latest()
								_update_weapon_visibility()
								weapons_changed.emit(get_current_weapons())

func _select_latest() -> void:
								_current_weapons.clear()
								if _dual_fire and _weapons.size() >= 2:
																_current_weapons.append(_weapons.size() - 2)
								if not _weapons.is_empty():
																_current_weapons.append(_weapons.size() - 1)

func get_current_weapons() -> Array[Weapon]:
								var result: Array[Weapon] = []
								for i in _current_weapons:
																if i < _weapons.size():
																								result.append(_weapons[i])
								if _dual_fire and is_instance_valid(_temporary_weapon):
																result.append(_temporary_weapon)
								return result


func set_temporary_dual_weapon(weapon: Weapon) -> void:
								if is_instance_valid(_temporary_weapon):
																clear_temporary_dual_weapon()
								_temporary_weapon = weapon
								if not is_instance_valid(weapon):
																return
								# Клон наследует текущий поворот и отражение руки от ActorAimer.
								weapon.reparent(pickup_marker_back, false)
								weapon.position = Vector2.ZERO
								weapon.visible = _dual_fire


func clear_temporary_dual_weapon() -> void:
								if not is_instance_valid(_temporary_weapon):
																_temporary_weapon = null
																return
								var weapon := _temporary_weapon
								_temporary_weapon = null
								weapon.hide()
								weapon.queue_free()

func get_weapons() -> Array[Weapon]:
								return _weapons

func weapon_count() -> int:
								return _weapons.size()

## Публичный способ задать активные стволы (двойная стрельба и т.п.).
func set_dual_selection(indices: Array[int]) -> void:
								var valid: Array[int] = []
								for i in indices:
																if i >= 0 and i < _weapons.size():
																								valid.append(i)
								if valid.is_empty():
																return
								_current_weapons = valid
								_update_weapon_visibility()
								weapons_changed.emit(get_current_weapons())

## Выдать оружие персонажу (спавнер при загрузке сейва, враги при спавне).
## Оружие с пола не подбирается, поэтому «переполнение» просто удаляет
## старейший ствол — на пол его выбросить нельзя.
func pickup_weapon(weapon: Weapon) -> void:
								if weapon == null or max_weapons <= 0 or _weapons.has(weapon):
																return
								if _weapons.size() >= max_weapons:
																_discard_oldest()

								weapon.get_parent().remove_child(weapon)
								pickup_marker_front.add_child(weapon)
								weapon.global_position = pickup_marker_front.global_position

								_weapons.append(weapon)
								if _weapons.size() >= 2:
																clear_temporary_dual_weapon()

								# При выдаче нового оружия делаем его активным
								_select_latest()
								_update_weapon_visibility()
								weapons_changed.emit(get_current_weapons())

## Замена предмета-ставки выпавшим в терминале: новый ствол встаёт ровно
## на место старого (тот же маркер, та же активность), старый исчезает —
## ничего не выбрасывается на пол.
func replace_weapon(old_weapon: Weapon, new_weapon: Weapon) -> bool:
								if old_weapon == null or new_weapon == null or not _weapons.has(old_weapon):
																return false
								var index := _weapons.find(old_weapon)
								var marker := old_weapon.get_parent() as Node2D
								_weapons[index] = new_weapon

								if new_weapon.get_parent() != null:
																new_weapon.get_parent().remove_child(new_weapon)
								if marker != null:
																marker.add_child(new_weapon)
																new_weapon.position = Vector2.ZERO
								else:
																pickup_marker_front.add_child(new_weapon)
																new_weapon.global_position = pickup_marker_front.global_position

								old_weapon.queue_free()
								_update_weapon_visibility()
								weapons_changed.emit(get_current_weapons())
								return true

## Старейший ствол удаляется целиком (без выброса на пол).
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

func switch_to_next_weapon() -> void:
								if _weapons.is_empty():
																return

								# Находим следующее неактивное оружие
								for i in range(_weapons.size()):
																var next_index = (_weapons.size() - 1 - i) % _weapons.size()
																if not _current_weapons.has(next_index):
																								_current_weapons = [next_index]
																								break

								_update_weapon_visibility()
								weapons_changed.emit(get_current_weapons())

func _update_weapon_visibility() -> void:
								for i in range(_weapons.size()):
																var weapon = _weapons[i]
																var is_active = _current_weapons.has(i)
																weapon.visible = is_active

																if is_active:
																								# Определяем позицию активного оружия
																								var position_in_active = _current_weapons.find(i)
																								var marker = pickup_marker_front if position_in_active == 0 else pickup_marker_back

																								if weapon.get_parent() != marker:
																																weapon.reparent(marker)
																								weapon.position = Vector2.ZERO
								if is_instance_valid(_temporary_weapon):
																_temporary_weapon.visible = _dual_fire
																if _temporary_weapon.get_parent() != pickup_marker_back:
																								_temporary_weapon.reparent(pickup_marker_back, false)
																_temporary_weapon.position = Vector2.ZERO
