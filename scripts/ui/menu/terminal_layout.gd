class_name TerminalLayout extends Resource
## Геометрия колёс терминала. Количество колёс задаёт игра (по одному на
## слот инвентаря), а этот ресурс - как они расставлены и какого размера.
## Зазор между колёсами берётся из глобальной темы (вариации
## TerminalWheels / TerminalWheelGrid), не отсюда.

enum Arrangement { LINE, GRID, SPIRAL }

@export_group("Arrangement")
## LINE - колёса в один ряд, GRID - сетка, SPIRAL - по окружности.
@export var arrangement: Arrangement = Arrangement.LINE
## Колонок в сетке (только для GRID).
@export_range(1, 16, 1) var grid_columns: int = 5
## Радиус окружности в пикселях (только для SPIRAL).
@export_range(32.0, 512.0, 1.0) var spiral_radius: float = 96.0

@export_group("Wheel")
## Видимых рядов (предметов) в каждом колесе.
@export_range(1, 8, 1) var visible_rows: int = 3
## Размер ячейки предмета внутри колеса (42 - как высота кнопки в теме).
@export var cell_size: Vector2i = Vector2i(42, 42)
