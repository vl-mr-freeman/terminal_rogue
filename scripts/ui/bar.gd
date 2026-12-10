class_name Bar extends Control

@onready var back_bar: TextureProgressBar = %"TextureProgressBar (Back)" 
@onready var front_bar: TextureProgressBar = %"TextureProgressBar (Front)"
@onready var timer: Timer = %"DelayTimer"

@export var front_tween_duration: float = 0.25
@export var back_tween_duration: float = 0.5

var _current_value: float = 0.0
var _max_value: float = 100.0

var _back_tween: Tween
var _front_tween: Tween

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

func set_current_value(new_value: float) -> void:
	new_value = clamp(new_value, 0.0, _max_value)
	
	if is_equal_approx(new_value, _current_value):
		return
		
	var is_damage: bool = new_value < _current_value
	_current_value = new_value
	
	_kill_all_animations()

	if is_damage:
		_front_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_front_tween.tween_property(front_bar, "value", _current_value, front_tween_duration)

		timer.start()
	else:
		back_bar.value = _current_value
		
		_front_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_front_tween.tween_property(front_bar, "value", _current_value, back_tween_duration)

func set_max_value(new_max: float) -> void:
	if is_equal_approx(new_max, _max_value):
		return
		
	_max_value = new_max
	front_bar.max_value = _max_value
	back_bar.max_value = _max_value
	
	if _current_value > _max_value:
		set_current_value(_max_value)

func _kill_all_animations() -> void:
	_kill_tween(_front_tween)
	_kill_tween(_back_tween)
	if timer.time_left > 0:
		timer.stop()

func _kill_tween(tween: Tween) -> void:
	if tween and tween.is_valid():
		tween.kill()
