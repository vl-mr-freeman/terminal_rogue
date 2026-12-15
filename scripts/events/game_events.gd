extends Node
## Факты игрового цикла, пересекающие границы компонентов.
## Каждый сигнал — свершившийся факт в прошедшем времени.

## Сгенерирована новая комната (первая при старте или следующая после зачистки).
signal room_generated(room_index: int, center_world: Vector2, spawn_points: Array[Vector2])

## Игрок простоял на trigger 3 секунды — пора начинать бой в текущей комнате.
signal battle_requested()

## Все волны текущей комнаты зачищены.
signal room_cleared()

signal next_room_requested()
