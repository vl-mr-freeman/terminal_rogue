class_name PauseMenu extends MenuScreen

const BUTTON_MATERIAL := preload("res://assets/materials/rain_glitch_ui_button.tres")
const FONT := preload("res://assets/fonts/TerminalRogue-Regular.ttf")
const DOUBLE_FIRE := preload("res://assets/sprites/ui/ability_double_fire.png")

@onready var _pause_buttons: HBoxContainer = $CanvasLayer/HBoxContainer
var _debug := CenterContainer.new()
var _feedback := Label.new()


func _ready() -> void:
        var open := _button(DOUBLE_FIRE, _open_debug)
        open.tooltip_text = "DEBUG"
        _pause_buttons.get_parent().add_child(open)
        open.set_anchors_preset(Control.PRESET_TOP_RIGHT)
        open.position = Vector2(get_viewport_rect().size.x - 213, 16)
        open.name = "OpenDebug"
        _build_debug_menu()
        super._ready()


func _build_debug_menu() -> void:
        _debug.name = "DebugItems"
        $CanvasLayer.add_child(_debug)
        _debug.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        _debug.hide()
        var rows := VBoxContainer.new()
        _debug.add_child(rows)
        var weapons := _section(rows, "WEAPONS", 6)
        var passives := _section(rows, "PASSIVES", 7)
        for item in RewardCatalog.build_items():
                var grid := weapons if item.kind == "weapon" else passives
                var button := _button(item.texture, _grant.bind(item))
                button.tooltip_text = item.id
                grid.add_child(button)

        var actions := _section(rows, "ACTIVE", 1)
        # Единственный реализованный слот уже занят двойной стрельбой.
        actions.add_child(_button(DOUBLE_FIRE, _select_double_fire))
        _style_label(_feedback)
        rows.add_child(_feedback)
        var back := TextureButton.new()
        back.texture_normal = preload("res://assets/sprites/ui/resume.png")
        back.texture_pressed = preload("res://assets/sprites/ui/resume_pressed.png")
        back.material = BUTTON_MATERIAL
        back.pressed.connect(_close_debug)
        back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        rows.add_child(back)


func _section(rows: VBoxContainer, title: String, columns: int) -> GridContainer:
        var label := Label.new()
        label.text = title
        _style_label(label)
        rows.add_child(label)
        var grid := GridContainer.new()
        grid.columns = columns
        grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        rows.add_child(grid)
        return grid


func _style_label(label: Label) -> void:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.add_theme_font_override("font", FONT)
        label.add_theme_font_size_override("font_size", 12)


func _button(icon: Texture2D, action: Callable) -> TextureButton:
        var button := TextureButton.new()
        button.texture_normal = preload("res://assets/sprites/ui/skill.png")
        button.texture_pressed = preload("res://assets/sprites/ui/skill_pressed.png")
        button.material = BUTTON_MATERIAL
        button.custom_minimum_size = Vector2(42, 42)
        button.pressed.connect(action)
        var image := TextureRect.new()
        image.texture = icon
        image.material = BUTTON_MATERIAL
        image.mouse_filter = Control.MOUSE_FILTER_IGNORE
        image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        button.add_child(image)
        image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
        return button


func _open_debug() -> void:
        if not get_tree().paused or not _pause_buttons.is_visible_in_tree():
                return
        _pause_buttons.hide()
        $CanvasLayer/OpenDebug.hide()
        _feedback.text = "DEBUG"
        _debug.show()


func _close_debug() -> void:
        _debug.hide()
        $CanvasLayer/OpenDebug.show()
        _pause_buttons.show()


func _on_show_started() -> void:
        _close_debug()


func _debug_player() -> CharacterBody2D:
        if get_tree().paused and _debug.is_visible_in_tree() and _debug.can_process():
                for node in get_tree().get_nodes_in_group("Player"):
                        if node is CharacterBody2D and not node.is_queued_for_deletion():
                                return node
        return null


func _select_double_fire() -> void:
        var player := _debug_player()
        if player and player.get_node_or_null("ActorAbility") is ActorAbility:
                # Повторный выбор не сбрасывает заряд или таймеры.
                _feedback.text = "DOUBLE FIRE EQUIPPED"


func _grant(item: Dictionary) -> void:
        var player := _debug_player()
        if not player:
                return
        var world := get_tree().current_scene
        var saves := world.get_node_or_null("SaveFlow") as SaveFlow
        if not saves:
                return
        if item.kind == "passive":
                var passive := player.get_node("PassiveAbility") as PassiveAbility
                if not passive.apply_passive(item.passive_id):
                        return
                _feedback.text = item.id
        else:
                var equipment := player.get_node("ActorEquipment") as ActorEquipment
                var scene := load(item.scene) as PackedScene
                if scene == null:
                        return
                var instance := scene.instantiate()
                if not equipment.equip_new_weapon(instance as Weapon):
                        instance.queue_free()
                        return
                _feedback.text = item.id
        saves.begin_debug_session()

func _on_touch_screen_button_quit_released() -> void:
        # Плавный выход: menu_pause уходит в глитчи (set_target делает это
        # Menu), затем весь мир испаряется (TileMapGenerator), и только
        # после этого Menu перезагружает сцену.
        GameEvents.quit_requested.emit()

func _on_touch_screen_button_settings_released() -> void:
        MenuEvents.menu_requested.emit(MenuEvents.Type.SETTINGS, true)

func _on_touch_screen_button_resume_released() -> void:
        MenuEvents.menu_requested.emit(MenuEvents.Type.INGAME, false)
