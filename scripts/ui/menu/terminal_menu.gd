class_name TerminalMenu extends MenuScreen

const PUNCH_DURATION := 0.2
const PUNCH_AMPLITUDE := 0.12

@onready var wheel: TerminalWheel = $"CanvasLayer/Wheel"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

var _terminal: Terminal
var _punch_time := -1.0


func _ready() -> void:
	super._ready()
	wheel.spin_finished.connect(_on_wheel_spin_finished)


func open_for_terminal(terminal: Terminal) -> void:
	if wheel.is_spinning() or terminal.is_reward_claimed():
		return
	_terminal = terminal
	MenuEvents.menu_requested.emit(MenuEvents.Type.TERMINAL, false)


func _process(_delta: float) -> void:
	if _punch_time < 0.0:
		return
	_punch_time += RealTime.delta(self)
	var t := clampf(_punch_time / PUNCH_DURATION, 0.0, 1.0)
	var scale_factor := 1.0 + PUNCH_AMPLITUDE * sin(t * PI)
	selected_frame.scale = Vector2.ONE * scale_factor
	if t >= 1.0:
		selected_frame.scale = Vector2.ONE
		_punch_time = -1.0


func _on_show_started() -> void:
	if not is_instance_valid(_terminal):
		return
	wheel.setup(_terminal.display_entries(), _terminal.reward_profile)
	var entry := _terminal.current_offer()
	if entry == null:
		entry = _terminal.roll_offer()
	if entry:
		wheel.spin(entry)


func _on_hide_started() -> void:
	wheel.stop()
	_terminal = null
	_punch_time = -1.0
	selected_frame.scale = Vector2.ONE


func _on_touch_screen_button_retry_released() -> void:
	if wheel.is_spinning() or not is_instance_valid(_terminal):
		return
	var entry := _terminal.roll_offer()
	if entry:
		wheel.spin(entry)


func _on_touch_screen_button_select_pressed() -> void:
	if wheel.is_spinning() or not is_instance_valid(_terminal):
		return
	_terminal.grant_item(wheel.current_entry())


func _on_wheel_spin_finished(_entry: TerminalLootEntry) -> void:
	selected_frame.pivot_offset = selected_frame.size / 2.0
	_punch_time = 0.0
