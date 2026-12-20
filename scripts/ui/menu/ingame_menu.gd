class_name InGameMenu extends MenuScreen

@onready var _health_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Health)/Bar (Health)"
@onready var _protection_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer/Bar (Protection)"
@onready var _skill_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Skill)"
@onready var _shoot_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Shoot)"
@onready var _passive_icon: TextureRect = $"CanvasLayer/VBoxContainer (Statistics)/TextureRect (Passive)"
@onready var _score_label: Label = $"CanvasLayer/Label (Score)"

@onready var _save: TextureRect = $"CanvasLayer/TextureRect (Save)"
@onready var _save_timer := Timer.new()

var _reloading := false
var _reload_tween: Tween
var _dimmed_icons: Dictionary[Texture2D, Texture2D] = {}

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

		# Текущий счёт в HUD: слушаем PlayerScore — источник
		# очков не важен (враг, терминал), label просто рисует.
		PlayerScore.score_changed.connect(_on_score_changed)
		_score_label.text = "%04d" % PlayerScore.current

		SaveEvents.saved.connect(_on_saved)
		_save_timer.wait_time = 1.5
		_save_timer.one_shot = true
		_save_timer.timeout.connect(_on_save_timer_timeout)
		add_child(_save_timer)

		_skill_bar.max_value = 100.0

func _on_health_changed(current: float, max: float) -> void:
		_health_bar.set_max_value(max)
		_health_bar.set_current_value(current)

func _on_protection_changed(current: float, max: float) -> void:
		_protection_bar.set_max_value(max)
		_protection_bar.set_current_value(current)

func _on_ammo_changed(current: int, max: int) -> void:
		if _reloading:
				return
		_shoot_bar.step = 1.0
		_shoot_bar.max_value = max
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

func _on_score_changed(current: int, _best: int) -> void:
		_score_label.text = "%04d" % current

func _on_passive_changed(passive_id: String, active: bool) -> void:
		_passive_icon.visible = not passive_id.is_empty()
		if passive_id.is_empty():
			_passive_icon.texture = null
			return
		var icon := load("res://assets/sprites/abilities/passive_%s.png" % passive_id) as Texture2D
		_passive_icon.texture = icon if active else _dimmed_icon(icon)

func _dimmed_icon(icon: Texture2D) -> Texture2D:
		# rain_glitch читает альфу текстуры напрямую, игнорируя modulate.
		if not _dimmed_icons.has(icon):
				var image := icon.get_image()
				if image.is_compressed():
						image.decompress()
				image.convert(Image.FORMAT_RGBA8)
				for y in image.get_height():
						for x in image.get_width():
								var pixel := image.get_pixel(x, y)
								pixel.a *= 0.35
								image.set_pixel(x, y, pixel)
				_dimmed_icons[icon] = ImageTexture.create_from_image(image)
		return _dimmed_icons[icon]

func _on_player_died() -> void:
		MenuEvents.menu_requested.emit(MenuEvents.Type.GAMEOVER, false)

func _on_touch_screen_button_pause_released() -> void:
		MenuEvents.menu_requested.emit(MenuEvents.Type.PAUSE, false)

func _on_saved() -> void:
	if self._save_timer.is_stopped():
		self._save_timer.start()
	self._save.visible = true

func _on_save_timer_timeout() -> void:
	self._save_timer.stop()
	self._save.visible = false
