class_name InGameMenu extends MenuScreen

@export var menu: Menu # TODO: Replace with PlayerEvents

@onready var _health_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Health)/Bar (Health)"
@onready var _protection_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer/Bar (Protection)"
@onready var _skill_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Skill)"
@onready var _shoot_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Shoot)"

# TODO: Replace with PlayerEvents
func _process(_delta: float) -> void:
	_health_bar.set_current_value(menu.director._player_controller.health._health_current)
	_health_bar.set_max_value(menu.director._player_controller.health._health_max)
	_protection_bar.set_current_value(menu.director._player_controller.health._protection_current)
	_protection_bar.set_max_value(menu.director._player_controller.health._health_max)
	
	_skill_bar.value = menu.director._player_controller.ability._current
	
	var current_weapons = menu.director._player_controller.equipment.get_current_weapons()
	if not current_weapons.is_empty():
		var current_weapon = current_weapons[0]
		if current_weapon._is_reloading:
			_shoot_bar.step = 0.01
			_shoot_bar.max_value = current_weapon.reload_time
			_shoot_bar.value = current_weapon.reload_time - current_weapon._reload_timer.time_left
		else:
			_shoot_bar.step = 1.0
			_shoot_bar.max_value = current_weapon.ammo
			_shoot_bar.value = current_weapon._current_ammo

func _on_touch_screen_button_pause_released() -> void:
	MenuEvents.menu_requested.emit(MenuEvents.Type.PAUSE)
