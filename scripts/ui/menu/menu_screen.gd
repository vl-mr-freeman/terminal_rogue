class_name MenuScreen extends Control

signal show_started

signal show_finished

signal hide_started

signal hide_finished
const GLITCH_SHADER_PATH := "res://assets/shaders/rain_glitch.gdshader"
const GLITCHABLE_TYPES: Array[String] = [
                "TextureRect", "TouchScreenButton", "TextureProgressBar", "Sprite2D", "NinePatchRect",
]
const SHADER_PROVEN_TYPES: Array[String] = [
                "TextureRect", "TouchScreenButton", "TextureProgressBar", "Sprite2D", "NinePatchRect", "Label",
]
const INTERACTIVE_TYPES: Array[String] = ["TouchScreenButton", "BaseButton", "Slider"]

@export var materialize_duration: float = 0.5
@export var evaporate_duration: float = 0.45
@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

var _shader_material: ShaderMaterial
var _entries: Array[Dictionary] = []
var _input_locks: Dictionary = {}
var _target := false
var _progress := 0.0
var _fx_time := 0.0
var _driver: GlitchDriver

func _ready() -> void:
                _collect_glitch_targets()
                _canvas_layer.visible = false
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
                                if _canvas_layer.visible:
                                                _push_shader_time()
                                return
                var speed := 1.0 / maxf(materialize_duration if _target else evaporate_duration, 0.01)
                _progress = clampf(_progress + (speed * dt if _target else -speed * dt), 0.0, 1.0)
                _apply_visuals()
                _canvas_layer.visible = _progress > 0.0
                if _target and _progress >= 1.0:
                                _on_show_finished()
                                show_finished.emit()
                elif not _target and _progress <= 0.0:
                                _on_hide_finished()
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
                _canvas_layer.visible = value
                _set_input_locked(not value)
                if value:
                                _apply_visuals()

func _apply_visuals() -> void:
                var eased := smoothstep(0.0, 1.0, _progress)
                for entry in _entries:
                                var mat: ShaderMaterial = entry.mat
                                if mat != null:
                                                mat.set_shader_parameter("materialize", eased)
                                                mat.set_shader_parameter("time_override", _fx_time)
                                if entry.get("alpha", false) or mat == null:
                                                (entry.item as CanvasItem).modulate.a = eased

func _push_shader_time() -> void:
                for entry in _entries:
                                var mat: ShaderMaterial = entry.mat
                                if mat != null:
                                                mat.set_shader_parameter("time_override", _fx_time)

func _collect_glitch_targets() -> void:
                _shader_material = _make_glitch_material()
                for node in _canvas_layer.find_children("*", "CanvasItem", true, false):
                                var item := node as CanvasItem
                                if item == null:
                                                continue
                                if item.use_parent_material:
                                                continue
                                var mat := item.material as ShaderMaterial
                                if mat != null and GlitchFx.is_glitch_shader(mat) and GlitchFx.has_uniform(mat.shader, &"materialize"):
                                                item.material = mat.duplicate()
                                                GlitchFx.ensure_shader_support(item.material)
                                                _entries.append({item = item, mat = item.material,
                                                                                                                alpha = not _is_shader_proven_type(item)})
                                elif mat != null and GlitchFx.is_glitch_shader(mat):
                                                item.material = _shader_material
                                                _entries.append({item = item, mat = _shader_material,
                                                                                                                alpha = not _is_shader_proven_type(item)})
                                elif item is Label:
                                                _entries.append({item = item, mat = null, alpha = true})
                                elif _is_glitchable_type(item):
                                                item.material = _shader_material
                                                _entries.append({item = item, mat = _shader_material, alpha = false})
                                elif mat != null:
                                                item.material = mat.duplicate()
                                                _entries.append({item = item, mat = item.material, alpha = true})

func _is_shader_proven_type(item: CanvasItem) -> bool:
                for type_name in SHADER_PROVEN_TYPES:
                                if item.is_class(type_name):
                                                return true
                return false

func _is_glitchable_type(item: CanvasItem) -> bool:
                for type_name in GLITCHABLE_TYPES:
                                if item.is_class(type_name):
                                                return true
                return false

func _make_glitch_material() -> ShaderMaterial:
                var mat := ShaderMaterial.new()
                mat.shader = load(GLITCH_SHADER_PATH)
                mat.set_shader_parameter("flat_sprite", true)
                mat.set_shader_parameter("rain_enabled", false)
                mat.set_shader_parameter("glitch_fps", 18.0)
                mat.set_shader_parameter("glitch_block", 2.0)
                mat.set_shader_parameter("tear_height", 4.0)
                mat.set_shader_parameter("tear_max", 8.0)
                mat.set_shader_parameter("tear_amount", 0.5)
                mat.set_shader_parameter("glitch_noise", 0.5)
                mat.set_shader_parameter("dropout_amount", 0.65)
                mat.set_shader_parameter("echo_amount", 0.5)
                mat.set_shader_parameter("echo_offset", 2.0)
                mat.set_shader_parameter("flash_amount", 0.5)
                mat.set_shader_parameter("idle_chance", 0.0)
                mat.set_shader_parameter("fx_glitch", 1.2)
                mat.set_shader_parameter("fx_band", 0.18)
                mat.set_shader_parameter("materialize", 1.0)
                mat.set_shader_parameter("time_override", 0.0)
                return mat

func _set_input_locked(locked: bool) -> void:
                if locked:
                                for type_name in INTERACTIVE_TYPES:
                                                for node in _canvas_layer.find_children("*", type_name, true, false):
                                                                if _input_locks.has(node):
                                                                                continue
                                                                _input_locks[node] = node.process_mode
                                                                node.process_mode = Node.PROCESS_MODE_DISABLED
                else:
                                for node in _input_locks.keys():
                                                if is_instance_valid(node):
                                                                node.process_mode = _input_locks[node]
                                _input_locks.clear()

func _on_show_started() -> void:
                pass

func _on_show_finished() -> void:
                pass

func _on_hide_started() -> void:
                pass

func _on_hide_finished() -> void:
                pass
