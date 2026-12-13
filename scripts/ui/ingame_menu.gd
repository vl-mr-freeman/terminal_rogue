class_name InGameMenu extends Control

@export var pause_menu: PauseMenu

@onready var _health_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Health)/Bar (Health)"
@onready var _protection_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer/Bar (Protection)"
@onready var _skill_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Skill)"
@onready var _shoot_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Shoot)"

@onready var _segment_count: Label = $"CanvasLayer/Label (SegmentCount)"
@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

@onready var audio_stream: AudioStreamPlayer2D = $AudioStreamPlayer2D

func set_visibility(visible: bool) -> void:
	_canvas_layer.visible = visible

func _ready() -> void:
	PlayerEvents.health_changed.connect(_on_player_health_changed)
	PlayerEvents.protection_changed.connect(_on_player_health_changed)

func _on_player_health_changed(current: float, max: float):
	_health_bar.set_max_value(max)
	_health_bar.set_current_value(current)

func _on_player_proteciton_changed(current: float, max: float):
	_protection_bar.set_max_value(max)
	_protection_bar.set_current_value(current)



#func _process(delta: float) -> void:
	#_skill_bar.value = director._player_controller.ability._current
	#
	#var current_weapons = director._player_controller.equipment.get_current_weapons()
	#if not current_weapons.is_empty():
		#var current_weapon = current_weapons[0]
		#if current_weapon._is_reloading:
			#_shoot_bar.step = 0.01
			#_shoot_bar.max_value = current_weapon.reload_time
			#_shoot_bar.value = current_weapon.reload_time - current_weapon._reload_timer.time_left
		#else:
			#_shoot_bar.step = 1.0
			#_shoot_bar.max_value = current_weapon.ammo
			#_shoot_bar.value = current_weapon._current_ammo

func _on_touch_screen_button_pause_released() -> void:
	audio_stream.stream = AudioSources.BUTTON_PRESSED
	audio_stream.play()
	get_tree().paused = true
	pause_menu.set_visibility(true)
	set_visibility(false)
