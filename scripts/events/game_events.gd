extends Node
## Факты игрового цикла, пересекающие границы компонентов.
## Каждый сигнал — свершившийся факт в прошедшем времени.

## Комната проявилась из глитчей и готова (первая при старте или
## очередная после перегенерации). Слушают TilemapEnemySpawner
## (начать бой), SaveFlow (чекпоинт).
signal room_generated(room_index: int, center_world: Vector2, spawn_points: Array[Vector2])

## Игрок простоял на trigger hold_time секунд — генератор мира
## создаёт/пересоздаёт комнату, после чего прилетит room_generated.
signal battle_requested()

## Все волны текущей комнаты зачищены — триггер возвращается из глитчей.
signal room_cleared()

signal terminal_consumed()
