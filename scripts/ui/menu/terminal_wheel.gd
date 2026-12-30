class_name TerminalWheel extends Control
## Колонка-колесо терминала, устроенная как классический слот-автомат.
## В wheel_column.tscn всё уже стоит: окно ровно на три предмета (42 x 126)
## и кольцо из пяти слотов - три видны, два работают на краях при прокрутке.
## Код не создаёт ни одного узла интерфейса: он читает раскладку слотов из
## сцены, прокручивает полосу, а слот, целиком вышедший за верхний край окна,
## переносит в конец кольца, подставляя ему иконку и свечение редкости.
## Разгон, торможение и тик на каждую смену предмета - из оригинального колеса.

signal spin_started

signal spin_finished(entry: TerminalLootEntry)

@export_group("Spin")
## Минимальный ход колеса в предметах. От четырёх: приз подставляется в слот
## за три клетки до остановки, чтобы до старта спина его нельзя было подсмотреть.
@export_range(4, 100, 1) var min_spin_steps: int = 15
@export_range(4, 100, 1) var max_spin_steps: int = 25
@export_range(0.5, 10.0, 0.1) var spin_duration: float = 3.5
@export_group("Audio")
## Звук старта прокрутки - назначается в редакторе.
@export var spin_sound: AudioStream
## Звук на каждую смену предмета в среднем ряду - назначается в редакторе.
@export var tick_sound: AudioStream

@onready var _strip: Control = $"Window/Strip"
@onready var _selected_frame: NinePatchRect = $"Frame (Selected)"

var _slots: Array[Control] = []
var _entries: Array[TerminalLootEntry] = []
var _center: Control
var _result: TerminalLootEntry
var _selected := false
var _step_size := 1.0
var _ring_size := 0.0
var _spinning := false
var _spin_elapsed := 0.0
var _spin_steps := 0
var _passed := 0


func _ready() -> void:
		# Кольцо целиком собрано в сцене: код лишь запоминает слоты по порядку
		# сверху вниз и находит тот, что стоит по середине окна.
		for child in _strip.get_children():
				if child is Control:
						_slots.append(child)
		_slots.sort_custom(_lower_than)
		if _slots.size() < 4:
				push_error("TerminalWheel: the strip needs at least 4 slots in the scene")
				return
		_measure_strip()
		_refresh_center()


func setup(entries: Array[TerminalLootEntry], center_entry: TerminalLootEntry = null) -> void:
		if _slots.is_empty():
				return
		_entries = entries
		_kill_spin()
		_arrange_ring()
		for slot in _slots:
				_set_slot_item(slot, _roll_weighted_entry())
		if center_entry != null and _center != null:
				# По середине - текущий предмет игрока для этого слота.
				_set_slot_item(_center, center_entry)
		_update_items_visibility()


func spin(result: TerminalLootEntry) -> void:
		if _spinning or _slots.is_empty():
				return
		if _entries.is_empty():
				push_warning("TerminalWheel: the entries list is empty, nothing to spin")
				return
		_result = result
		_kill_spin()
		_arrange_ring()
		_spin_steps = maxi(randi_range(min_spin_steps, max_spin_steps), 4)
		_spin_elapsed = 0.0
		_passed = 0
		_spinning = true
		spin_started.emit()
		_play(spin_sound)
		set_process(true)


func is_spinning() -> bool:
		return _spinning


func stop() -> void:
		if not _spinning:
				return
		_kill_spin()
		_arrange_ring()
		_refresh_center()
		_update_items_visibility()


func current_entry() -> TerminalLootEntry:
		if _center == null:
				return null
		return _center.get_meta(&"entry") as TerminalLootEntry


func play_reward(entry: TerminalLootEntry) -> void:
		if entry != null and entry.rarity != null:
				_play(entry.rarity.drop_sound)


func set_selected(value: bool) -> void:
		_selected = value
		_selected_frame.visible = value
		_update_items_visibility()


func _update_items_visibility() -> void:
		# Видны только предметы выбранной колонки: у неё открыты все три ряда,
		# у остальных - только предмет по середине. Крутящаяся колонка всегда
		# показывает все три ряда, чтобы прокрутка не мигала.
		for slot in _slots:
				slot.visible = _selected or _spinning or slot == _center


func _process(_delta: float) -> void:
		if not _spinning:
				return
		_spin_elapsed += RealTime.delta(self)
		var t := clampf(_spin_elapsed / maxf(spin_duration, 0.01), 0.0, 1.0)
		# Торможение из оригинального колеса: резкий разгон и мягкий стоп.
		var eased := 1.0 - pow(1.0 - t, 4.0)
		_strip.position.y = -eased * float(_spin_steps) * _step_size
		var passed := int(floor(eased * float(_spin_steps)))
		while _passed < passed:
				_passed += 1
				_on_cell_passed(_passed)
		if t >= 1.0:
				_finish_spin()


func _lower_than(a: Control, b: Control) -> bool:
		return a.position.y < b.position.y


func _measure_strip() -> void:
		# Шаг ячеек и длина кольца измеряются по раскладке сцены один раз,
		# никаких констант в коде. Живые позиции слотов брать нельзя:
		# при прокрутке они постоянно переносятся по кольцу.
		_step_size = maxf(_slots[1].position.y - _slots[0].position.y, 1.0)
		_ring_size = _step_size * float(_slots.size())


func _on_cell_passed(step_index: int) -> void:
		# Одна клетка прошла средний ряд. Слот, целиком вышедший за верхний
		# край окна, переносится в конец кольца и получает следующий предмет.
		# Приз подставляется в слот при переносе за три клетки до остановки:
		# он входит в окно только за клетку до остановки и встаёт по середине.
		var slot := _topmost_slot()
		slot.position.y += _ring_size
		var entry := _roll_weighted_entry()
		if step_index == _spin_steps - 3:
				entry = _result
		_set_slot_item(slot, entry)
		_play(tick_sound)


func _topmost_slot() -> Control:
		var top: Control = _slots[0]
		for slot in _slots:
				if slot.position.y < top.position.y:
						top = slot
		return top


func _finish_spin() -> void:
		_spinning = false
		set_process(false)
		_arrange_ring()
		_refresh_center()
		_update_items_visibility()
		spin_finished.emit(current_entry())


func _kill_spin() -> void:
		_spinning = false
		set_process(false)


func _arrange_ring() -> void:
		# Покой: полоса стоит на нуле, слоты выровнены по сетке ячеек.
		# Сдвиг на длину кольца не меняет на экране ни одного пикселя,
		# а округление к сетке нужно только при экстренном stop() на ходу.
		for slot in _slots:
				var y := floorf((slot.position.y + _strip.position.y) / _step_size + 0.5) * _step_size
				slot.position.y = fposmod(y, _ring_size)
		_strip.position.y = 0.0


func _refresh_center() -> void:
		# По середине окна стоит слот, чей центр совпадает с центром окна.
		for slot in _slots:
				if is_equal_approx(slot.position.y + slot.size.y * 0.5, size.y * 0.5):
						_center = slot
						return
		_center = null


func _set_slot_item(slot: Control, entry: TerminalLootEntry) -> void:
		slot.set_meta(&"entry", entry)
		(slot.get_node("Icon") as TextureRect).texture = entry.icon if entry != null else null
		# Свечение за предметом - текстура редкости (backdrop) из терминала.
		var tier := entry.rarity if entry != null else null
		(slot.get_node("RarityBackdrop") as TextureRect).texture = tier.backdrop if tier != null else null


func _roll_weighted_entry() -> TerminalLootEntry:
		if _entries.is_empty():
				return null
		return _entries.pick_random() as TerminalLootEntry


func _play(stream: AudioStream) -> void:
		if stream != null:
				Sfx.play_stream(stream)
