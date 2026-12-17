class_name MenuScreen extends Control
## Экран меню с плавным появлением/исчезновением через глитч (rain_glitch).
##
## Принцип работы:
##  - Узлы под CanvasLayer, у которых уже стоит материал rain_glitch,
##    растворяются через uniform materialize (0 = нет, 1 = на месте).
##    Материал дублируется для узла, чтобы экраны не мешали друг другу.
##  - Текстурным узлам без материала назначается общий глитч-материал;
##    «не картинные» узлы (Label) плавно гаснут через alpha.
##  - На время исчезновения интерактивные узлы (кнопки, слайдеры)
##    блокируются (PROCESS_MODE_DISABLED), чтобы «уезжающее» меню не
##    принимало клики — рисование при этом продолжается.
##  - Анимация идёт по РЕАЛЬНОМУ времени (RealTime), поэтому глитчится
##    даже при Engine.time_scale = 0 и включённой паузе сцены.
##
## ВАЖНО: анимация крутится не в _process экрана, а в отдельном узле
## GlitchDriver — наследники могут спокойно объявлять свои _ready/_process.
## Наследники, определяющие _ready, обязаны вызывать super._ready().
## Хуки для наследников: _on_show_started() / _on_show_finished() /
## _on_hide_started() / _on_hide_finished().

signal show_started
signal show_finished
signal hide_started
signal hide_finished

const GLITCH_SHADER_PATH := "res://assets/shaders/rain_glitch.gdshader"
## Типы узлов, которым можно назначить глитч-материал, если своего нет.
const GLITCHABLE_TYPES: Array[String] = [
		"TextureRect", "TouchScreenButton", "TextureProgressBar", "Sprite2D", "NinePatchRect",
]
## Типы, у которых глитч-материал в сцене точно работает (проверено).
## Для них достаточно самого материала; остальным (HSlider, UIJoystick и
## любые Control, рисующие темой/детьми) добавляем alpha-страховку.
const SHADER_PROVEN_TYPES: Array[String] = [
		"TextureRect", "TouchScreenButton", "TextureProgressBar", "Sprite2D", "NinePatchRect",
]
## Типы интерактивных узлов, блокируемых на время исчезновения.
const INTERACTIVE_TYPES: Array[String] = ["TouchScreenButton", "BaseButton", "Slider"]

@export var materialize_duration: float = 0.5
@export var evaporate_duration: float = 0.45

@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

var _shader_material: ShaderMaterial      # общий материал для узлов без своего
var _entries: Array[Dictionary] = []      # {item: CanvasItem, mat: ShaderMaterial|null}
var _input_locks: Dictionary = {}         # узел -> исходный process_mode
var _target := false
var _progress := 0.0                      # 0 = скрыт, 1 = показан (линейно)
var _fx_time := 0.0                       # реальное время для шейдера
var _driver: GlitchDriver


func _ready() -> void:
		_collect_glitch_targets()
		# Стартовое состояние в любом случае задаёт Menu (snap_visible).
		_canvas_layer.visible = false
		_progress = 0.0
		_target = false
		_driver = GlitchDriver.new()
		_driver.screen = self
		add_child(_driver)


## Отдельный узел-драйвер, чтобы не занимать _process самого экрана:
## наследники (GameoverMenu, TerminalMenu) объявляют свой _process,
## который иначе «затер» бы анимацию родителя.
class GlitchDriver extends Node:
		var screen: MenuScreen

		func _ready() -> void:
				# Драйвер тикает даже при паузе (get_tree().paused и
				# time_scale = 0): меню должны жить в глитчах всегда,
				# замирают только объекты на сцене.
				process_mode = Node.PROCESS_MODE_ALWAYS

		func _process(_delta: float) -> void:
				# delta здесь масштабирована Engine.time_scale, поэтому
				# экран тикает по реальному времени (см. RealTime).
				screen._tick(RealTime.delta(self))


func _tick(dt: float) -> void:
		_fx_time += dt
		var done := (_target and _progress >= 1.0) or (not _target and _progress <= 0.0)
		if done:
				# Переход завершён — materialize не трогаем. Но РЕАЛЬНОЕ время
				# в шейдер подаём ДО СИХ ПОР, пока экран виден: иначе
				# time_override застывает на моменте конца перехода и
				# «простой» глитч кнопок/фона/логотипа умирает, а дождь
				# замирает (TIME стоит при Engine.time_scale = 0).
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


## Анимированное появление/исчезновение экрана (использует Menu).
func set_target(value: bool) -> void:
		if _target == value:
				return
		var was_hidden := _progress <= 0.0
		var was_shown := _progress >= 1.0
		_target = value
		# Исчезающее меню не должно принимать клики; появившееся — готово.
		_set_input_locked(not value)
		if value and was_hidden:
				_on_show_started()
				show_started.emit()
		elif not value and was_shown:
				_on_hide_started()
				hide_started.emit()


## Мгновенно показать/скрыть без анимации (начальная настройка при загрузке).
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
				# Alpha-страховка: узлы, чей рендеринг может идти мимо
				# шейдера (HSlider рисует темой, UIJoystick — детьми с
				# use_parent_material), гарантированно плавно гаснут.
				if entry.get("alpha", false) or mat == null:
						(entry.item as CanvasItem).modulate.a = eased


## Живая подача реального времени в шейдеры экрана (в простое):
## глитч-шум и дождь анимируются даже при остановленном времени.
func _push_shader_time() -> void:
		for entry in _entries:
				var mat: ShaderMaterial = entry.mat
				if mat != null:
						mat.set_shader_parameter("time_override", _fx_time)


## Собираем все CanvasItem экрана: кому — материал глитча, кому — alpha.
func _collect_glitch_targets() -> void:
		_shader_material = _make_glitch_material()
		for node in _canvas_layer.find_children("*", "CanvasItem", true, false):
				var item := node as CanvasItem
				if item == null:
						continue
				# Дети с use_parent_material наследуют материал родителя —
				# он уже обработан отдельно, трогать их нельзя.
				if item.use_parent_material:
						continue

				var mat := item.material as ShaderMaterial
				if mat != null and GlitchFx.is_glitch_shader(mat) and GlitchFx.has_uniform(mat.shader, &"materialize"):
						item.material = mat.duplicate()
						GlitchFx.ensure_shader_support(item.material)
						_entries.append({item = item, mat = item.material,
														alpha = not _is_shader_proven_type(item)})
				elif mat != null and GlitchFx.is_glitch_shader(mat):
						# Копия глитч-шейдера без uniform materialize: переход
						# на ней не работает — подменяем на наш рабочий материал.
						item.material = _shader_material
						_entries.append({item = item, mat = _shader_material,
														alpha = not _is_shader_proven_type(item)})
				elif item is Label:
						_entries.append({item = item, mat = null, alpha = true})
				elif _is_glitchable_type(item):
						item.material = _shader_material
						_entries.append({item = item, mat = _shader_material, alpha = false})
				elif mat != null:
						# Прочие рисующие узлы со своим материалом (HSlider,
						# UIJoystick и любые Control-узлы): раньше они вообще
						# не попадали в список и не глитчились. Теперь их
						# материал дублируется и анимируется, а modulate
						# страхует переход, если тема рисует мимо шейдера.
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


## Материал по умолчанию для «некрашеных» узлов: тот же rain_glitch,
## но без дождя и с умеренной силой эффектов.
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


## Блокировка ввода: узел с PROCESS_MODE_DISABLED перестаёт получать
## _input/gui_input, но продолжает РИСОВАТЬСЯ — глитч виден полностью.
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


# ════════════════════════════════════════════════════════════════════
#  Хуки для наследников
# ════════════════════════════════════════════════════════════════════

func _on_show_started() -> void:
		pass


func _on_show_finished() -> void:
		pass


func _on_hide_started() -> void:
		pass


func _on_hide_finished() -> void:
		pass
