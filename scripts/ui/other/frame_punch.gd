class_name FramePunch
extends Control

const DURATION := 0.2
const AMPLITUDE := 0.12

var _times: Dictionary = {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func punch(frame: Control, amplitude: float = AMPLITUDE) -> void:
	if frame == null:
		return
	frame.pivot_offset = frame.size / 2.0
	_times[frame] = { elapsed = 0.0, amplitude = amplitude }
	set_process(true)

func clear() -> void:
	_times.clear()
	set_process(false)

func _process(_delta: float) -> void:
	for frame in _times.keys():
		if not is_instance_valid(frame):
			_times.erase(frame)
			continue
		var entry: Dictionary = _times[frame]
		var elapsed: float = entry.elapsed + RealTime.delta(self)
		var t := clampf(elapsed / DURATION, 0.0, 1.0)
		frame.scale = Vector2.ONE * (1.0 + entry.amplitude * sin(t * PI))
		if t >= 1.0:
			frame.scale = Vector2.ONE
			_times.erase(frame)
		else:
			entry.elapsed = elapsed
	if _times.is_empty():
		set_process(false)
