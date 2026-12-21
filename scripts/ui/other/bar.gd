class_name Bar extends Control
@onready var back_bar: TextureProgressBar = %"TextureProgressBar (Back)"
@onready var front_bar: TextureProgressBar = %"TextureProgressBar (Front)"
@onready var timer: Timer = %"DelayTimer"

@export var front_tween_duration: float = 0.25
@export var back_tween_duration: float = 0.5

var _current_value := 0.0
var _max_value := 100.0
var _back_tween: Tween
var _front_tween: Tween

var current_value: float:
	get:
		return _current_value
	set(new_value):
		if front_bar == null:
			return
		var next := clampf(new_value, 0.0, _max_value)
		if is_equal_approx(next, _current_value):
			return
		var is_damage: bool = next < _current_value
		_current_value = next
		_kill_all_animations()
		if is_damage:
			_front_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_front_tween.tween_property(front_bar, "value", _current_value, front_tween_duration)
			timer.start()
		else:
			back_bar.value = _current_value
			_front_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_front_tween.tween_property(front_bar, "value", _current_value, back_tween_duration)

var max_value: float:
	get:
		return _max_value
	set(value):
		_max_value = maxf(value, 0.0)
		if front_bar == null:
			return
		front_bar.max_value = _max_value
		back_bar.max_value = _max_value
		if _current_value > _max_value:
			current_value = _max_value


func _ready() -> void:
	front_bar.value = _current_value
	back_bar.value = _current_value
	front_bar.max_value = _max_value
	back_bar.max_value = _max_value
	timer.timeout.connect(_on_delay_timer_timeout)


func _on_delay_timer_timeout() -> void:
	_kill_tween(_back_tween)
	_back_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_back_tween.tween_property(back_bar, "value", _current_value, back_tween_duration)


func _kill_all_animations() -> void:
	_kill_tween(_front_tween)
	_kill_tween(_back_tween)
	if timer.time_left > 0:
		timer.stop()


func _kill_tween(tween: Tween) -> void:
	if tween and tween.is_valid():
		tween.kill()
