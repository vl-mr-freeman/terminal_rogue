@tool
class_name UIJoystick extends Control

signal joystick_moved(input_vector: Vector2)
signal joystick_pressed
signal joystick_released

@export_group("Визуал")
@export var base_texture: Texture2D:
	set(value):
		base_texture = value
		_update_visuals()
@export var stick_texture: Texture2D:
	set(value):
		stick_texture = value
		_update_visuals()
@export var stick_pressed_texture: Texture2D:
	set(value):
		stick_pressed_texture = value
		_update_visuals()

@export_group("Настройки")
@export var max_distance := 50.0 # Радиус, на который может отклониться стик
@export var deadzone := 5.0      # Мертвая зона
@export var return_speed := 10.0 # Скорость возврата в центр

var _is_pressed := false
var _base_sprite: TextureRect
var _stick_sprite: TextureRect
var _center_pos: Vector2

func _ready() -> void:
	# Создаем визуальные элементы, если их нет
	if not _base_sprite:
		_base_sprite = TextureRect.new()
		_base_sprite.name = "Base"
		_base_sprite.set_anchors_preset(Control.PRESET_FULL_RECT)
		_base_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_base_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_base_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_base_sprite)

	if not _stick_sprite:
		_stick_sprite = TextureRect.new()
		_stick_sprite.name = "Stick"
		_stick_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_stick_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_stick_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_stick_sprite)
	
	# Ждем кадр, чтобы размеры Control применились
	await get_tree().process_frame
	_update_layout()
	_update_visuals()

# Обновляем позицию центра при изменении размера экрана или узла
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_layout()
		if not _is_pressed and _stick_sprite:
			_stick_sprite.position = _center_pos - (_stick_sprite.size / 2.0)

func _update_layout() -> void:
	_center_pos = size / 2.0

# Обновляет текстуры и размеры
func _update_visuals() -> void:
	if not is_inside_tree(): return
	
	if _base_sprite:
		_base_sprite.texture = base_texture
		
	if _stick_sprite:
		_stick_sprite.texture = stick_texture if not _is_pressed else stick_pressed_texture
		
		if _stick_sprite.texture:
			# ВАЖНО: Принудительно задаем размер спрайта стика, равный размеру текстуры
			_stick_sprite.size = _stick_sprite.texture.get_size()
			
			# Если джойстик не зажат, ставим его в центр
			if not _is_pressed and _stick_sprite.position == Vector2.ZERO:
				_stick_sprite.position = _center_pos - (_stick_sprite.size / 2.0)

# Вся магия ввода происходит здесь!
func _gui_input(event: InputEvent) -> void:
	# Обрабатываем нажатие (поддерживаем и мышь, и чистый тач)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_press(event.position)
		else:
			_on_release()
		accept_event()
		
	elif event is InputEventScreenTouch:
		if event.pressed and not _is_pressed:
			_on_press(event.position)
		elif not event.pressed and _is_pressed:
			_on_release()
		accept_event()

	# Обрабатываем движение
	elif event is InputEventMouseMotion and _is_pressed:
		_update_stick(event.position)
		accept_event()
		
	elif event is InputEventScreenDrag and _is_pressed:
		_update_stick(event.position)
		accept_event()

func _on_press(click_pos: Vector2) -> void:
	_is_pressed = true
	joystick_pressed.emit()
	_update_visuals() # Меняем текстуру на нажатую
	_update_stick(click_pos)

func _on_release() -> void:
	_is_pressed = false
	joystick_released.emit()
	joystick_moved.emit(Vector2.ZERO)
	_update_visuals() # Возвращаем обычную текстуру

func _update_stick(click_pos: Vector2) -> void:
	if not _stick_sprite: return

	var offset = click_pos - _center_pos
	var distance = offset.length()

	# Ограничиваем движение стика радиусом
	if distance > max_distance:
		offset = offset.normalized() * max_distance

	# Двигаем визуальный стик (вычитаем половину размера для центрирования)
	_stick_sprite.position = _center_pos + offset - (_stick_sprite.size / 2.0)

	# Вычисляем значение для отправки в игру (от -1 до 1)
	var output = Vector2.ZERO
	if distance > deadzone:
		output = offset / max_distance
	
	joystick_moved.emit(output)

func _process(delta: float) -> void:
	# Плавный возврат стика в центр, если палец отпущен
	if not _is_pressed and _stick_sprite:
		var target_pos = _center_pos - (_stick_sprite.size / 2.0)
		_stick_sprite.position = _stick_sprite.position.lerp(target_pos, return_speed * delta)

func _on_joystick_moved(input_vector: Vector2) -> void:
	Input.action_press("move_left", -input_vector.x)
	Input.action_press("move_right", input_vector.x)
	Input.action_press("move_up", -input_vector.y)
	Input.action_press("move_down", input_vector.y)
