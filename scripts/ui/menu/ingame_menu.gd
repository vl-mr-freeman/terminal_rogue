class_name InGameMenu extends MenuScreen

@onready var _health_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Health)/Bar (Health)"
@onready var _protection_bar: Bar = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer/Bar (Protection)"
@onready var _skill_icon: TextureRect = $"CanvasLayer/Container (Buttons)/TextureRect (Skill)"
@onready var _skill_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Skill)"
@onready var _shoot_bar: TextureProgressBar = $"CanvasLayer/Container (Buttons)/TextureProgressBar (Shoot)"
@onready var _passive_box: HBoxContainer = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Abilities)/Box (Passives)"
@onready var _debuff_box: HBoxContainer = $"CanvasLayer/VBoxContainer (Statistics)/HBoxContainer (Abilities)/Box (Debuffs)"
@onready var _score_label: Label = $"CanvasLayer/Container (Score)/Label (Score)"
@onready var _added_label: Label = $"CanvasLayer/Container (Score)/Label (Added Score)"
@onready var _multiplier_label: Label = $"CanvasLayer/Container (Score)/Label (Multiplier)"

const ADDED_GAP := 4.0
const POP_SCALE := 1.45
const POP_TIME := 0.28
const MERGE_TIME := 0.45
const GLITCH_TIME := 0.25

var _reloading := false
var _reload_tween: Tween
var _merge_tween: Tween
var _displayed := 0
var _pop_tweens: Dictionary = {}
var _mat_tweens: Dictionary = {}

var _dimmed_icons: Dictionary[Texture2D, Texture2D] = {}

func _ready() -> void:
		super._ready()
		PlayerEvents.health_changed.connect(_on_health_changed)
		PlayerEvents.protection_changed.connect(_on_protection_changed)
		PlayerEvents.ammo_changed.connect(_on_ammo_changed)
		PlayerEvents.reload_started.connect(_on_reload_started)
		PlayerEvents.reload_timing_changed.connect(_sync_reload)
		PlayerEvents.reload_finished.connect(_on_reload_finished)
		PlayerEvents.ability_changed.connect(_on_ability_changed)
		PlayerEvents.ability_charge_changed.connect(_on_ability_charge_changed)
		PlayerEvents.passives_changed.connect(_on_passives_changed)
		PlayerEvents.debuffs_changed.connect(_on_debuffs_changed)
		PlayerEvents.died.connect(_on_player_died)
		PlayerScore.score_changed.connect(_on_score_changed)
		PlayerScore.score_awarded.connect(_on_score_awarded)
		PlayerScore.added_updated.connect(_on_added_updated)
		PlayerScore.added_merged.connect(_on_added_merged)
		_on_passives_changed(PlayerEvents.passive_effects())
		_on_debuffs_changed(PlayerEvents.debuff_effects())
		_displayed = PlayerScore.current
		_score_label.text = _format_score(_displayed)
		_added_label.visible = false
		_multiplier_label.visible = false
		_update_score_layout()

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

func _on_ability_changed(_reward_id: String, icon: Texture2D) -> void:
		_skill_icon.texture = icon

func _on_ability_charge_changed(current: float, maximum: float) -> void:
		_skill_bar.max_value = maximum
		_skill_bar.step = 0.01
		_skill_bar.value = current

func _on_score_changed(current: int) -> void:
		if PlayerScore.pending > 0:
				return
		_displayed = current
		_score_label.text = _format_score(_displayed)
		_update_score_layout()

func _on_score_awarded(_gained: int, _multiplier: float) -> void:
		if _merge_tween and _merge_tween.is_valid():
				_merge_tween.kill()
		for label in [_score_label, _added_label, _multiplier_label]:
				_pop(label)

func _on_added_updated(pending: int, multiplier: float) -> void:
		if pending <= 0:
				_added_label.visible = false
				_multiplier_label.visible = false
				return
		_added_label.text = "+%s" % _format_score(pending)
		_multiplier_label.text = "x%.1f" % multiplier
		if not _added_label.visible:
				_added_label.visible = true
				_multiplier_label.visible = true
				_tween_materialize(_added_label, 1.0, GLITCH_TIME)
				_tween_materialize(_multiplier_label, 1.0, GLITCH_TIME)
		_update_score_layout()

func _on_added_merged(_pending: int) -> void:
		_tween_materialize(_added_label, 0.0, GLITCH_TIME)
		_tween_materialize(_multiplier_label, 0.0, GLITCH_TIME)
		var hide_tween := create_tween()
		hide_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		hide_tween.tween_interval(GLITCH_TIME)
		hide_tween.tween_callback(_hide_added_labels)
		if _merge_tween and _merge_tween.is_valid():
				_merge_tween.kill()
		var from := float(_displayed)
		var to := float(PlayerScore.current)
		if is_equal_approx(from, to):
				return
		_merge_tween = create_tween()
		_merge_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_merge_tween.tween_method(_set_displayed_score, from, to, MERGE_TIME)

func _hide_added_labels() -> void:
		_added_label.visible = false
		_multiplier_label.visible = false

func _set_displayed_score(value: float) -> void:
		_displayed = roundi(value)
		_score_label.text = _format_score(_displayed)
		_update_score_layout()

func _format_score(value: int) -> String:
		if value < 10000:
				return str(value)
		if value < 1000000:
				return "%.1fK" % (value / 1000.0)
		return "%.2fM" % (value / 1000000.0)

func _update_score_layout() -> void:
		_score_label.reset_size()
		_added_label.reset_size()
		_multiplier_label.reset_size()
		var score_width := _score_label.size.x
		_score_label.position = Vector2(-score_width * 0.5, 0.0)
		_added_label.position = Vector2(score_width * 0.5 + ADDED_GAP, 0.0)
		var added_width := _added_label.size.x
		var mult_size := _multiplier_label.size
		_multiplier_label.position = _added_label.position \
						+ Vector2(added_width - mult_size.x, -mult_size.y + 2.0)
		for label in [_score_label, _added_label, _multiplier_label]:
				label.pivot_offset = label.size * 0.5

func _pop(label: Label) -> void:
		var existing: Tween = _pop_tweens.get(label)
		if existing and existing.is_valid():
				existing.kill()
		label.scale = Vector2.ONE * POP_SCALE
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(label, "scale", Vector2.ONE, POP_TIME) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_pop_tweens[label] = tween

func _tween_materialize(label: Label, target: float, duration: float) -> void:
		var existing: Tween = _mat_tweens.get(label)
		if existing and existing.is_valid():
				existing.kill()
		var mat := label.material as ShaderMaterial
		if mat == null:
				return
		var from := float(mat.get_shader_parameter(&"materialize"))
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_method(_set_materialize.bind(mat), from, target, duration)
		_mat_tweens[label] = tween

func _set_materialize(value: float, mat: ShaderMaterial) -> void:
		mat.set_shader_parameter(&"materialize", value)
		mat.set_shader_parameter(&"time_override", float(Time.get_ticks_msec()) / 1000.0)

func _on_passives_changed(effects: Array[PassiveEffect]) -> void:
		while _passive_box.get_child_count() < PassiveSlot.LIMIT:
				var icon := TextureRect.new()
				icon.custom_minimum_size = Vector2(16, 16)
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				_passive_box.add_child(icon)
				register_glitch_item(icon)
		for i in PassiveSlot.LIMIT:
				var view := _passive_box.get_child(i) as TextureRect
				view.visible = i < effects.size() and is_instance_valid(effects[i])
				if view.visible:
						var effect := effects[i]
						var slot := effect.get_parent() as PassiveSlot
						var texture := effect.display_icon()
						view.texture = _dimmed_icon(texture) if texture and slot and not slot.is_charged(effect) else texture
		_passive_box.visible = not effects.is_empty()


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

func _on_debuffs_changed(active: Array[DebuffEffect]) -> void:
		for child in _debuff_box.get_children():
				_debuff_box.remove_child(child)
				child.queue_free()
		var shown := false
		for debuff in active:
				if debuff == null or not is_instance_valid(debuff):
						continue
				var icon := TextureRect.new()
				icon.custom_minimum_size = Vector2(16, 16)
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.texture = debuff.display_icon()
				icon.modulate = Color.WHITE
				_debuff_box.add_child(icon)
				register_glitch_item(icon)
				shown = true
		_debuff_box.visible = shown


func _on_player_died() -> void:
		MenuEvents.emit_menu_requested(MenuEvents.Type.GAMEOVER, false)

func _on_touch_screen_button_pause_released() -> void:
		MenuEvents.emit_menu_requested(MenuEvents.Type.PAUSE, false)
