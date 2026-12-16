class_name Menu extends Control
## Корневой менеджер меню. Переключает экраны через глитч-переходы
## (MenuScreen.set_target) и управляет паузой игры через глобальный
## autoload TimeScale (Engine.time_scale трогает ТОЛЬКО он).
##
## Схема паузы: PAUSE / TERMINAL / GAMEOVER вызывают
## TimeScale.change_scale(0.0) — время плавно замедляется до полной
## остановки, и только по сигналу froze включается get_tree().paused.
## menu_main паузу больше НЕ включает: игра стартует с работающим временем
## (первая комната и игрок проявляются из глитчей в живом мире), но сам
## геймплей заблокирован — Menu шлёт gameplay_locked, а по нажатию Play —
## gameplay_unlocked (инпут игрока и спавн врагов слушают эти сигналы).
##
## menu_requested(type, overlay): overlay = true — экран открывается
## ПОВЕРХ текущего базового (настройки/статистика), false — смена базового.

const FREEZE_DURATION := 0.35   # реальных секунд на плавную остановку
const THAW_DURATION := 0.45     # реальных секунд на разгон времени

@onready var _menus : Dictionary[MenuEvents.Type, MenuScreen] = {
                MenuEvents.Type.MAIN: $MainMenu,
                MenuEvents.Type.INGAME: $InGameMenu,
                MenuEvents.Type.PAUSE: $PauseMenu,
                MenuEvents.Type.SETTINGS: $SettingsMenu,
                MenuEvents.Type.STATISTICS: $StatisticsMenu,
                MenuEvents.Type.GAMEOVER: $GameoverMenu,
                MenuEvents.Type.TERMINAL: $TerminalMenu,
}

## Меню, при которых время игры останавливается. menu_main здесь БОЛЬШЕ
## НЕТ: на старте игра работает, геймплей блокируется сигналами
## gameplay_locked / gameplay_unlocked, а не паузой.
@onready var _paused_menus := [MenuEvents.Type.PAUSE, MenuEvents.Type.TERMINAL, MenuEvents.Type.GAMEOVER]

var _base := MenuEvents.Type.MAIN
var _overlay := MenuEvents.Type.NONE
## Идёт финал (quit/retry): экраны растворяются, мир испаряется.
var _leaving := false
## Геймплей заблокирован (menu_main открыт): инпут игрока и игровые
## активности стоят до нажатия Play.
var _gameplay_locked := true

func _ready() -> void:
        MenuEvents.menu_requested.connect(_on_menu_requested)
        TimeScale.froze.connect(_on_time_scale_froze)
        GameEvents.quit_requested.connect(_on_quit_requested)
        GameEvents.restart_requested.connect(_on_restart_requested)
        GameEvents.world_evaporated.connect(_on_world_evaporated)

        # Все экраны стартуют скрытыми, а текущий (базовый) ПЛАВНО
        # проявляется из глитчей — в том числе menu_main в самом начале.
        for id in _menus:
                _menus[id].snap_visible(false)
        _menus[_base].set_target(true)

        # Старт БЕЗ паузы: время сразу идёт на полную, мир живёт. Геймплей
        # блокируется до нажатия Play (см. _apply_time_state).
        get_tree().paused = false
        TimeScale.set_instant(1.0)
        GameEvents.gameplay_locked.emit()

func _on_menu_requested(type: MenuEvents.Type, overlay := false) -> void:
        if type == MenuEvents.Type.NONE or _leaving:
                return
        if overlay:
                _toggle_overlay(type)
        else:
                _open_base(type)

func _open_base(type: MenuEvents.Type) -> void:
        _base = type
        _overlay = MenuEvents.Type.NONE
        _apply()

func _toggle_overlay(type: MenuEvents.Type) -> void:
        _overlay = MenuEvents.Type.NONE if _overlay == type else type
        _apply()

func _apply() -> void:
        # Уходящий экран растворяется в глитчах, приходящий — проявляется
        # из них (оба перехода идут одновременно, в реальном времени).
        for id in _menus:
                                        _menus[id].set_target(id == _base or id == _overlay)
        _apply_time_state()

## Плавная пауза/возобновление через TimeScale + блокировка геймплея.
func _apply_time_state() -> void:
        # Как только игрок покидает menu_main (нажал Play) — геймплей
        # разблокируется: игрок может двигаться, бой в первой комнате
        # стартует (см. TilemapEnemySpawner).
        if _gameplay_locked and _base != MenuEvents.Type.MAIN:
                _gameplay_locked = false
                GameEvents.gameplay_unlocked.emit()

        var should_freeze := _base in _paused_menus
        if should_freeze:
                if get_tree().paused:
                                        return  # время уже остановлено полностью
                # Плавно замедляемся к нулю; get_tree().paused включится
                # по сигналу froze (см. _on_time_scale_froze).
                TimeScale.change_scale(0.0, FREEZE_DURATION)
        else:
                get_tree().paused = false
                TimeScale.change_scale(1.0, THAW_DURATION)

func _on_time_scale_froze() -> void:
        # Время только что плавно остановилось — если меню всё ещё
        # «паузное», замораживаем сцену окончательно.
        if _base in _paused_menus:
                get_tree().paused = true


## ════════════════════════════════════════════════════════════════════
##  Общий финал «через глитчи» — единое место для quit_button
##  (menu_pause) и retry / автоперезапуска (menu_gameover):
##  1. ВСЕ видимые экраны — и базовый, и открытый поверх оверлей
##     (настройки/статистика) — медленно растворяются в глитчах;
##  2. TileMapGenerator испаряет весь мир (карта, игрок, враги, предметы);
##  3. по world_evaporated сцена спокойно перезагружается — на новой
##     menu_main, игрок и окружение снова проявятся из глитчей.
## ════════════════════════════════════════════════════════════════════
func _on_quit_requested() -> void:
        _fade_menus_and_evaporate()

func _on_restart_requested() -> void:
        _fade_menus_and_evaporate()

func _fade_menus_and_evaporate() -> void:
        if _leaving:
                return
        _leaving = true
        _base = MenuEvents.Type.NONE
        _overlay = MenuEvents.Type.NONE
        for id in _menus:
                _menus[id].set_target(false)
        GameEvents.world_evaporate_requested.emit()


func _on_world_evaporated() -> void:
        # Мир испарился: снимаем паузу и время — и перезагружаем сцену.
        TimeScale.set_instant(1.0)
        get_tree().paused = false
        get_tree().reload_current_scene()
