extends Node

signal room_generated(room_index: int, center_world: Vector2, spawn_points: Array[Vector2])

signal battle_requested()

signal room_cleared()

signal terminal_requested(terminal: Node2D)

signal terminal_prize_granted(offer: TerminalLootEntry, bet: TerminalLootEntry)

signal enemy_killed(by_ally: bool)

signal gameplay_locked()

signal gameplay_unlocked()

## Игрок выбрал режим (PvE/PvP/тренировка). Единственная точка, с которой
## начинается игровой процесс: разблокировка геймплея и спавн врагов.
signal game_mode_selected(mode: StringName)

signal quit_requested()

signal restart_requested()

signal world_evaporate_requested()

signal world_evaporated()

func emit_room_generated(room_index: int, center_world: Vector2, spawn_points: Array[Vector2]) -> void:
        room_generated.emit(room_index, center_world, spawn_points)

func emit_battle_requested() -> void:
        battle_requested.emit()

func emit_room_cleared() -> void:
        room_cleared.emit()

func emit_terminal_requested(terminal: Node2D) -> void:
        terminal_requested.emit(terminal)

func emit_terminal_prize_granted(offer: TerminalLootEntry, bet: TerminalLootEntry) -> void:
        terminal_prize_granted.emit(offer, bet)

func emit_enemy_killed(by_ally := false) -> void:
        enemy_killed.emit(by_ally)

func emit_gameplay_locked() -> void:
        gameplay_locked.emit()

func emit_gameplay_unlocked() -> void:
        gameplay_unlocked.emit()

func emit_game_mode_selected(mode: StringName) -> void:
        game_mode_selected.emit(mode)

func emit_quit_requested() -> void:
        quit_requested.emit()

func emit_restart_requested() -> void:
        restart_requested.emit()

func emit_world_evaporate_requested() -> void:
        world_evaporate_requested.emit()

func emit_world_evaporated() -> void:
        world_evaporated.emit()
