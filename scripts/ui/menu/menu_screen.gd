class_name MenuScreen extends Control

## Базовый класс экранов меню.
##
## Всё назначение материалов живёт в редакторе, не в коде:
##   - материал появления (m_matrix_ui.tres, resource_local_to_scene) назначен
##     на корневой узел каждой сцены меню — у каждого экрана своя копия;
##   - у внутренних элементов сцен включён use_parent_material — они наследуют
##     материал корня и глитчатся вместе с экраном.
##
## Скрипт ничего не обходит и не назначает: он только двигает uniform
## "materialize"/"time_override" материала корня, когда экран появляется или
## исчезает. Если элементу нужен собственный независимый глитч (очки в HUD),
## ему в редакторе назначается уникальная копия материала, а анимирует его
## владеющий им экран (InGameMenu) через хуки ниже.

signal show_started
signal show_finished
signal hide_started
signal hide_finished

const INTERACTIVE_TYPES: Array[String] = ["TouchScreenButton", "BaseButton", "Slider"]

@export var materialize_duration: float = 0.5
@export var evaporate_duration: float = 0.45

var _glitch_material: ShaderMaterial
var _input_locks: Dictionary = {}
var _target := false
var _progress := 0.0
var _fx_time := 0.0
var _driver: GlitchDriver


func _ready() -> void:
	var mat := material as ShaderMaterial
	if mat != null and mat.shader != null and GlitchFx.has_uniform(mat.shader, &"materialize"):
		_glitch_material = mat
	else:
		push_warning("MenuScreen (%s): на корне нет материала с uniform 'materialize' — переход будет простым затуханием" % name)
	visible = false
	_progress = 0.0
	_target = false
	_driver = GlitchDriver.new()
	_driver.screen = self
	add_child(_driver)


class GlitchDriver extends Node:
	var screen: MenuScreen

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		screen._tick(RealTime.delta(self))


func _tick(dt: float) -> void:
	_fx_time += dt
	var done := (_target and _progress >= 1.0) or (not _target and _progress <= 0.0)
	if done:
		if visible:
			_push_shader_time()
		return
	var speed := 1.0 / maxf(materialize_duration if _target else evaporate_duration, 0.01)
	_progress = clampf(_progress + (speed * dt if _target else -speed * dt), 0.0, 1.0)
	_apply_visuals()
	visible = _progress > 0.0
	if _target and _progress >= 1.0:
		show_finished.emit()
	elif not _target and _progress <= 0.0:
		hide_finished.emit()


func set_target(value: bool) -> void:
	if _target == value:
		return
	var was_hidden := _progress <= 0.0
	var was_shown := _progress >= 1.0
	_target = value
	_set_input_locked(not value)
	if value and was_hidden:
		_on_show_started()
		show_started.emit()
	elif not value and was_shown:
		_on_hide_started()
		hide_started.emit()


func snap_visible(value: bool) -> void:
	_target = value
	_progress = 1.0 if value else 0.0
	visible = value
	_set_input_locked(not value)
	_apply_visuals()


## Хуки для наследников: элементам с собственным материалом нужно синхронно
## с экраном появляться и исчезать (см. InGameMenu).
func _on_show_started() -> void:
	pass


func _on_hide_started() -> void:
	pass


func _apply_visuals() -> void:
	var eased := smoothstep(0.0, 1.0, _progress)
	if _glitch_material != null:
		_glitch_material.set_shader_parameter(&"materialize", eased)
		_glitch_material.set_shader_parameter(&"time_override", _fx_time)
	else:
		modulate.a = eased


func _push_shader_time() -> void:
	if _glitch_material != null:
		_glitch_material.set_shader_parameter(&"time_override", _fx_time)


func _set_input_locked(locked: bool) -> void:
	if locked:
		for type_name in INTERACTIVE_TYPES:
			for node in self.find_children("*", type_name, true, false):
				if _input_locks.has(node):
					continue
				_input_locks[node] = node.process_mode
				node.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		for node in _input_locks.keys():
			if is_instance_valid(node):
				node.process_mode = _input_locks[node]
		_input_locks.clear()
