class_name InGameMenu extends MenuScreen
@onready var _health_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Health)/Bar (Health)"
@onready var _protection_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer/Bar (Protection)"
@onready var _skill_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Skill)"
@onready var _shoot_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Shoot)"
@onready var _passive_icon: TextureRect = $"CanvasLayer/VBoxContainer (Statistics)/TextureRect (Passive)"
@onready var _score_label: Label = $"CanvasLayer/Label (Score)"
@onready var _joystick: UIJoystick = $"CanvasLayer/UIJoystick"

var _reloading := false
var _reload_tween: Tween


func _ready() -> void:
	super._ready()
	PlayerEvents.health_changed.connect(_on_health_changed)
	PlayerEvents.protection_changed.connect(_on_protection_changed)
	PlayerEvents.ammo_changed.connect(_on_ammo_changed)
	PlayerEvents.reload_started.connect(_on_reload_started)
	PlayerEvents.reload_timing_changed.connect(_sync_reload)
	PlayerEvents.reload_finished.connect(_on_reload_finished)
	PlayerEvents.ability_charge_changed.connect(_on_ability_charge_changed)
	PlayerEvents.passive_changed.connect(_on_passive_changed)
	PlayerEvents.died.connect(_on_player_died)
	PlayerScore.score_changed.connect(_on_score_changed)
	_joystick.joystick_moved.connect(PlayerEvents.emit_joystick_moved)
	_score_label.text = "%04d" % PlayerScore.current
	_skill_bar.max_value = 1.0


func _on_health_changed(current: float, max_value: float) -> void:
	_health_bar.max_value = max_value
	_health_bar.current_value = current


func _on_protection_changed(current: float, max_value: float) -> void:
	_protection_bar.max_value = max_value
	_protection_bar.current_value = current


func _on_ammo_changed(current: int, max_value: int) -> void:
	if _reloading:
		return
	_shoot_bar.step = 1.0
	_shoot_bar.max_value = max_value
	_shoot_bar.value = current


func _on_reload_started(duration: float) -> void:
	_sync_reload(duration, duration)


func _sync_reload(duration: float, remaining: float) -> void:
	if remaining <= 0.0:
		_on_reload_finished()
		return
	_reloading = true
	_shoot_bar.step = 0.01
	_shoot_bar.max_value = duration
	_shoot_bar.value = duration - remaining
	if _reload_tween and _reload_tween.is_valid():
		_reload_tween.kill()
	_reload_tween = create_tween().set_trans(Tween.TRANS_LINEAR)
	_reload_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_reload_tween.tween_property(_shoot_bar, "value", duration, remaining)


func _on_reload_finished() -> void:
	_reloading = false
	if _reload_tween and _reload_tween.is_valid():
		_reload_tween.kill()


func _on_ability_charge_changed(current: float, _max: float) -> void:
	_skill_bar.value = current


func _on_score_changed(current: int) -> void:
	_score_label.text = "%04d" % current


func _on_passive_changed(icon: Texture2D, active: bool) -> void:
	_passive_icon.texture = icon
	_passive_icon.visible = icon != null
	_passive_icon.modulate = Color.WHITE if active else Color(1.0, 1.0, 1.0, 0.35)


func _on_player_died() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.GAMEOVER, false)


func _on_touch_screen_button_pause_released() -> void:
	MenuEvents.emit_menu_requested(MenuEvents.Type.PAUSE, false)
