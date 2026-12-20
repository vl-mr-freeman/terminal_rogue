extends Node

signal health_changed(current: float, max: float)
signal protection_changed(current: float, max: float)

signal weapons_changed(scene_paths: Array[String])

signal ammo_changed(current: int, max: int)

signal reload_started(duration: float)
signal reload_finished()
signal reload_timing_changed(duration: float, remaining: float)

signal ability_charge_changed(current: float, max: float)

signal passive_changed(passive_id: String, active: bool)

signal died()
