extends Node

signal health_changed(current: float, max: float)
signal protection_changed(current: float, max: float)

## Список оружия игрока изменился (подобрал, выбросил, переключился).
signal weapons_changed(scene_paths: Array[String])

## Патроны активного оружия (current от 0 до max, или пустое после перезарядки).
signal ammo_changed(current: int, max: int)
signal reload_started(duration: float)
signal reload_finished()

signal ability_charge_changed(current: float, max: float)

signal died()
