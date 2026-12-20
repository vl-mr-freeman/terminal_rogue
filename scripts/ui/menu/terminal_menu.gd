class_name TerminalMenu extends MenuScreen
@onready var wheel: TerminalWheel = $"CanvasLayer/Wheel"
@onready var inventory_row: TerminalInventoryRow = $"CanvasLayer/InventoryRow"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

var _terminal: Terminal
var _offer: TerminalLootEntry
var _punch: FramePunch
var _owned_weapon_paths := PackedStringArray()
var _equipped_passive_path := ""
var _has_ability := false

func _ready() -> void:
        super._ready()
        _punch = FramePunch.new()
        add_child(_punch)
        wheel.spin_finished.connect(_on_wheel_spin_finished)
        inventory_row.selection_changed.connect(_on_inventory_selection_changed)
        GameEvents.terminal_requested.connect(_on_terminal_requested)
        PlayerEvents.inventory_reported.connect(_on_inventory_reported)

func _on_terminal_requested(terminal: Terminal) -> void:
        if wheel.is_spinning() or terminal == null:
                return
        _terminal = terminal
        MenuEvents.emit_menu_requested(MenuEvents.Type.TERMINAL, false)

func _on_inventory_reported(weapon_paths: PackedStringArray, passive_scene_path: String, has_ability: bool) -> void:
        _owned_weapon_paths = weapon_paths
        _equipped_passive_path = passive_scene_path
        _has_ability = has_ability

func punch_frame(frame: TextureRect) -> void:
        _punch.punch(frame)

func _on_show_started() -> void:
        if not is_instance_valid(_terminal):
                return
        wheel.stop()
        inventory_row.setup_items(_owned_entries())

func _on_hide_started() -> void:
        wheel.stop()
        inventory_row.clear()
        _terminal = null
        _offer = null
        _punch.clear()
        selected_frame.scale = Vector2.ONE

func _on_touch_screen_button_play_pressed() -> void:
        if not is_instance_valid(_terminal) or wheel.is_spinning():
                return
        var bet := inventory_row.current_entry()
        if bet == null:
                return
        _offer = _terminal.roll_offer(bet.category, bet)
        if _offer == null:
                return
        inventory_row.locked = true
        wheel.spin(_offer)
        if not wheel.is_spinning():
                inventory_row.locked = false

func _on_touch_screen_button_cancel_pressed() -> void:
        if wheel.is_spinning():
                return
        MenuEvents.emit_menu_requested(MenuEvents.Type.INGAME, false)

func _on_inventory_selection_changed(entry: TerminalLootEntry) -> void:
        if entry == null or not is_instance_valid(_terminal) or wheel.is_spinning():
                return
        _offer = null
        wheel.setup(_terminal.entries_for_category(entry.category))

func _on_wheel_spin_finished(_landed: TerminalLootEntry) -> void:
        inventory_row.locked = false
        if not is_instance_valid(_terminal) or _offer == null:
                return
        punch_frame(selected_frame)
        inventory_row.punch_selection()
        var bet := inventory_row.current_entry()
        _terminal.claim_offer(_offer, bet)
        if bet != null:
                inventory_row.replace_item(bet, _offer)
        _offer = null

func _owned_entries() -> Array[TerminalLootEntry]:
        var result: Array[TerminalLootEntry] = []
        var seen := {}
        for category: TerminalLootEntry.Category in [TerminalLootEntry.Category.WEAPON, TerminalLootEntry.Category.PASSIVE, TerminalLootEntry.Category.ACTIVE]:
                for entry in _terminal.entries_for_category(category):
                        if entry == null or seen.has(entry.reward_id) or not _is_owned(entry):
                                continue
                        seen[entry.reward_id] = true
                        result.append(entry)
        return result

func _is_owned(entry: TerminalLootEntry) -> bool:
        match entry.category:
                TerminalLootEntry.Category.WEAPON:
                        return entry.scene != null and _owned_weapon_paths.has(entry.scene.resource_path)
                TerminalLootEntry.Category.PASSIVE:
                        return entry.passive_scene != null and entry.passive_scene.resource_path == _equipped_passive_path
                _:
                        return _has_ability
