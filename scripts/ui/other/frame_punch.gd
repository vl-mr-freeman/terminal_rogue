class_name FramePunch
extends Control

const DURATION := 0.2
const AMPLITUDE := 0.12

var _times: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func punch(frame: TextureRect) -> void:
	if frame == null:
		return
	frame.pivot_offset = frame.size / 2.0
	_times[frame] = 0.0
	set_process(true)


func clear() -> void:
	_times.clear()
	set_process(false)


func _process(_delta: float) -> void:
	for frame in _times.keys():
		var elapsed: float = _times[frame] + RealTime.delta(self)
		var t := clampf(elapsed / DURATION, 0.0, 1.0)
		frame.scale = Vector2.ONE * (1.0 + AMPLITUDE * sin(t * PI))
		if t >= 1.0:
			frame.scale = Vector2.ONE
			_times.erase(frame)
		else:
			_times[frame] = elapsed
	if _times.is_empty():
		set_process(false)
