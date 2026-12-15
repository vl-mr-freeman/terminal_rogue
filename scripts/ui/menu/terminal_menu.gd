class_name TerminalMenu extends MenuScreen

@export_group("Wheel")
@export var spin_duration: float = 3.5       # Время вращения (сек)
@export var total_strip_items: int = 50      # Длина ленты предметов

@export_group("Items")
# Формат элемента: {"id": String, "texture": Texture2D, "weight": float}
@export var loot_table: Array[Dictionary] = []
# Текстура самой рамки слота (зелёный контур). Если не задана — возьмётся из TextureRect (1)
@export var slot_frame_texture: Texture2D

@onready var scroll_container: ScrollContainer = $"CanvasLayer/ScrollContainer"
@onready var items_row: HBoxContainer = $"CanvasLayer/ScrollContainer/HBoxContainer"
@onready var selected_frame: TextureRect = $"CanvasLayer/TextureRect (Selected)"

var _is_spinning: bool = false
var _is_ready_wheel: bool = false
var _current_index: int = 0
var _pending_win_index: int = -1
var _selected_item: Dictionary = {}

var _strip_items: Array[TextureRect] = []
var _tween: Tween


func _ready() -> void:
	await _setup_wheel()


func _setup_wheel() -> void:
	# 1. Собираем прототипы из HBoxContainer
	var prototypes: Array[TextureRect] = []
	for child in items_row.get_children():
		if child is TextureRect:
			prototypes.append(child)

	if prototypes.is_empty():
		push_error("В HBoxContainer нет ни одного TextureRect!")
		return

	# 2. Размер слота берём из белой рамки TextureRect (Selected), без fallback-размера
	var slot_size: Vector2 = selected_frame.size
	if slot_size.x <= 0.0 or slot_size.y <= 0.0:
		slot_size = prototypes[0].size

	# Текстура рамки слота
	if slot_frame_texture == null:
		slot_frame_texture = prototypes[0].texture

	# Если таблица выпадения пуста — заполняем её текстурами прототипов с равным весом
	if loot_table.is_empty():
		for i in range(prototypes.size()):
			loot_table.append({
				"id": "item_%d" % i,
				"texture": prototypes[i].texture,
				"weight": 1.0
			})

	# Удаляем старые 5 узлов
	for child in items_row.get_children():
		items_row.remove_child(child)
		child.queue_free()

	# 3. Настраиваем ScrollContainer
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll_container.clip_contents = true

	# 4. Отступы по краям, чтобы любой предмет мог встать в центр
	var half_view: float = scroll_container.size.x / 2.0
	var spacer_width: float = maxf(0.0, half_view - slot_size.x / 2.0)

	var left_spacer := Control.new()
	left_spacer.name = "LeftSpacer"
	left_spacer.custom_minimum_size = Vector2(spacer_width, slot_size.y)
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items_row.add_child(left_spacer)

	# 5. Генерируем длинную ленту из total_strip_items слотов
	_strip_items.clear()
	for i in range(total_strip_items):
		var slot := _create_slot(slot_size)
		items_row.add_child(slot)
		_strip_items.append(slot)
		_set_slot_item(slot, _roll_weighted_item())

	var right_spacer := Control.new()
	right_spacer.name = "RightSpacer"
	right_spacer.custom_minimum_size = Vector2(spacer_width, slot_size.y)
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	items_row.add_child(right_spacer)

	# 6. Ждём полной сортировки контейнеров (2-3 кадра)
	items_row.queue_sort()
	await get_tree().process_frame
	await get_tree().process_frame

	# 7. Стартуем из СЕРЕДИНЫ ленты, чтобы слева и справа всегда были слоты
	_current_index = int(total_strip_items / 2.0)
	scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)

	# Ещё один кадр, чтобы ScrollContainer точно не сбросил scroll_horizontal в 0
	await get_tree().process_frame
	scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)

	_selected_item = _strip_items[_current_index].get_meta("item_data", {})
	_is_ready_wheel = true


func _create_slot(slot_size: Vector2) -> TextureRect:
	var slot := TextureRect.new()
	slot.custom_minimum_size = slot_size
	slot.size = slot_size
	slot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slot.stretch_mode = TextureRect.STRETCH_SCALE
	slot.texture = slot_frame_texture
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 4
	icon.offset_top = 4
	icon.offset_right = -4
	icon.offset_bottom = -4
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)

	return slot


func _set_slot_item(slot: TextureRect, item_data: Dictionary) -> void:
	slot.set_meta("item_data", item_data)
	var icon := slot.get_node_or_null("Icon") as TextureRect
	if icon:
		icon.texture = item_data.get("texture", null)


func _roll_weighted_item() -> Dictionary:
	if loot_table.is_empty():
		return {}

	var total_weight := 0.0
	for entry in loot_table:
		total_weight += maxf(0.0, float(entry.get("weight", 1.0)))

	if total_weight <= 0.0:
		return loot_table[randi() % loot_table.size()]

	var roll := randf() * total_weight
	var acc := 0.0
	for entry in loot_table:
		acc += maxf(0.0, float(entry.get("weight", 1.0)))
		if roll <= acc:
			return entry

	return loot_table.back()


func _on_touch_screen_button_retry_pressed() -> void:
	if not _is_ready_wheel or _is_spinning:
		return
	_is_spinning = true
	_spin_wheel()


func _on_touch_screen_button_select_pressed() -> void:
	if _is_spinning or not _is_ready_wheel:
		return

	var item_id = _selected_item.get("id", "unknown")
	print("Выбран предмет: ", item_id)
	# Здесь ваша логика выдачи предмета и закрытия меню


func _spin_wheel() -> void:
	if _tween and _tween.is_running():
		_tween.kill()

	var min_target: int = _current_index + 15
	var max_target: int = _current_index + 25

	# Если лента подошла к концу — тихо переносим в начало для бесконечного вращения
	if max_target >= _strip_items.size() - 2:
		_current_index = 10
		scroll_container.scroll_horizontal = _get_scroll_for_index(_current_index)
		min_target = _current_index + 15
		max_target = _current_index + 25

	_pending_win_index = randi_range(min_target, max_target)

	# Гарантируем точное попадание по вероятностям в целевую ячейку
	var win_item := _roll_weighted_item()
	_set_slot_item(_strip_items[_pending_win_index], win_item)

	var start_scroll: float = float(scroll_container.scroll_horizontal)
	var target_scroll: float = float(_get_scroll_for_index(_pending_win_index))

	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_QUART)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_scroll_value, start_scroll, target_scroll, spin_duration)
	_tween.finished.connect(_on_spin_finished)


func _set_scroll_value(value: float) -> void:
	scroll_container.scroll_horizontal = int(round(value))


func _on_spin_finished() -> void:
	_is_spinning = false
	_current_index = _pending_win_index
	_selected_item = _strip_items[_current_index].get_meta("item_data", {})

	if selected_frame:
		var punch := create_tween()
		selected_frame.pivot_offset = selected_frame.size / 2.0
		punch.tween_property(selected_frame, "scale", Vector2(1.12, 1.12), 0.08)
		punch.tween_property(selected_frame, "scale", Vector2.ONE, 0.12)


func _get_scroll_for_index(index: int) -> int:
	if index < 0 or index >= _strip_items.size():
		return 0
	var item: TextureRect = _strip_items[index]
	var item_center_x: float = item.position.x + (item.size.x / 2.0)
	var target: float = item_center_x - (scroll_container.size.x / 2.0)
	return int(round(target))
