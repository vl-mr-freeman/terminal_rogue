class_name UISfx extends Node2D

var _wiring := [
	["TouchScreenButton", &"pressed", &"released"],
	["BaseButton", "button_down", "button_up"],
	["Slider", "drag_started", "drag_ended"],
]


func _ready() -> void:
	wire(get_parent())


func wire(root: Node) -> void:
	for entry in _wiring:
		for node in root.find_children("*", entry[0], true, false):
			_wire_node(node, entry[1], entry[2])


func _wire_node(node: Node, pressed_signal: StringName, released_signal: StringName) -> void:
	if node.has_meta(&"no_sfx"):
		return
	var press: Callable = Sfx.play_press
	var release: Callable = Sfx.play_release
	var path: Variant = node.get_meta(&"pressed_sound", "")
	if path is String and not path.is_empty() and load(path) is AudioStream:
		press = Sfx.play_stream.bind(load(path))
	path = node.get_meta(&"released_sound", "")
	if path is String and not path.is_empty() and load(path) is AudioStream:
		release = Sfx.play_stream.bind(load(path))
	_connect(node, pressed_signal, press)
	_connect(node, released_signal, release)


func _connect(node: Node, signal_name: StringName, callable: Callable) -> void:
	if not node.has_signal(signal_name):
		return
	if node.is_connected(signal_name, callable):
		return
	node.connect(signal_name, callable)
