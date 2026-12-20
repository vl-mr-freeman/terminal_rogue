class_name ActorEquipment extends Node2D

## Состав или активный выбор оружия изменились (подбор, выброс, переключение,
## двойной ствол). Payload — текущие активные стволы.
signal weapons_changed(active_weapons: Array[Weapon])

@export_range(0, 10, 1) var max_weapons := 2
@export var pickup_marker_front: Marker2D
@export var pickup_marker_back: Marker2D
@export var drop_marker: Marker2D

var _weapons: Array[Weapon] = []
var _current_weapons: Array[int] = []
var _dual_fire := false
var _temporary_weapon: Weapon


func _ready() -> void:
        # Первичная синхронизация: подписчики сцены (WeaponControl и др.) получают
        # стартовый состав стволов сразу, не дожидаясь первого подбора.
        weapons_changed.emit(get_current_weapons())


## Реакция на «взаимодействие» (кнопка equip у игрока): подобрать оружие
## с земли, включить терминал или переключить ствол. Детектор и способность —
## соседи по сцене актёра.
func handle_interact_pressed() -> void:
        var detector := get_parent().get_node_or_null("Weapon Detector") as ActorDetector
        var target: Node2D = detector.get_nearest_target() if detector else null
        if target:
                var item := target.get_parent()
                if item is Weapon and item.is_pickable():
                        pickup_weapon(item)
                        return
                if item is Terminal and not item.is_reward_claimed():
                        item.interact()
                        return
        var ability := get_parent().get_node_or_null("ActorAbility") as ActorAbility
        if weapon_count() > 1 and (ability == null or not ability.is_dual_fire_active()):
                switch_to_next_weapon()


## Реакция на смену ближайшей цели weapon-детектора (враги): безоружный
## враг подбирает ближайшее оружие. Работает только у «включённого» актёра
## (гейт жизненного цикла врага).
func pickup_nearby_weapon(target: Node2D) -> void:
        var root := get_parent() as ActorMovement
        if root and not root.enabled:
                return
        if weapon_count() > 0 or target == null:
                return
        var weapon := target.get_parent() as Weapon
        if weapon and weapon.is_pickable():
                pickup_weapon(weapon)


## Перепроверка ближайшего оружия после включения врага: событие детектора
## могло прийти, пока враг был ещё выключен (спавн).
func recheck_nearby_weapon() -> void:
        var detector := get_parent().get_node_or_null("Weapon Detector") as ActorDetector
        if detector:
                pickup_nearby_weapon(detector.get_nearest_target())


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
                weapon.set_pickable(false)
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

func drop_weapon(index: int) -> Weapon:
                if index < 0 or index >= _weapons.size():
                                return null
                
                var weapon: Weapon = _weapons[index]
                _weapons.remove_at(index)
                
                # Обновляем индексы в _current_weapons
                for i in range(_current_weapons.size() - 1, -1, -1):
                                if _current_weapons[i] > index:
                                                _current_weapons[i] -= 1
                                elif _current_weapons[i] == index:
                                                _current_weapons.remove_at(i)
                
                weapon.get_parent().remove_child(weapon)
                get_tree().current_scene.add_child(weapon)
                weapon.global_position = drop_marker.global_position
                weapon.visible = true
                weapon.set_pickable(true)
                
                # Если не осталось активных оружий, но есть другие - активируем последнее
                if _current_weapons.is_empty() && !_weapons.is_empty():
                                _current_weapons = [_weapons.size() - 1]
                
                _update_weapon_visibility()
                weapons_changed.emit(get_current_weapons())
                return weapon

func drop_current_weapon() -> Weapon:
                if _weapons.is_empty():
                                return null
                return drop_weapon(_weapons.size() - 1)


func pickup_weapon(weapon: Weapon) -> void:
                if max_weapons <= 0 or _weapons.has(weapon) or not weapon.is_pickable():
                                return
                if _weapons.size() >= max_weapons:
                                drop_weapon(0)  # Выбрасываем самое старое оружие
                
                weapon.get_parent().remove_child(weapon)
                pickup_marker_front.add_child(weapon)
                weapon.global_position = pickup_marker_front.global_position
                weapon.set_pickable(false)
                
                _weapons.append(weapon)
                if _weapons.size() >= 2:
                                clear_temporary_dual_weapon()
                
                # При подборе нового оружия делаем его активным
                _select_latest()
                _update_weapon_visibility()
                weapons_changed.emit(get_current_weapons())

## Выдача нового экземпляра без выброса. При двойной стрельбе
## заменяем передний ствол, боезапас которого отображает HUD.
func equip_new_weapon(weapon: Weapon) -> bool:
                if max_weapons <= 0 or weapon == null or weapon.get_parent() != null:
                                return false
                if weapon_count() < max_weapons:
                                add_child(weapon)
                                weapon.set_pickable(true)
                                pickup_weapon(weapon)
                                return true
                if _current_weapons.is_empty():
                                return false

                var slot := _current_weapons[0]
                var previous := _weapons[slot]
                pickup_marker_front.add_child(weapon)
                weapon.set_pickable(false)
                _weapons[slot] = weapon
                previous.hide()
                previous.queue_free()
                _update_weapon_visibility()
                weapons_changed.emit(get_current_weapons())
                return true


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
