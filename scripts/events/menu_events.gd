extends Node2D

enum Type { NONE, MAIN, INGAME, PAUSE, SETTINGS, STATISTICS, GAMEOVER, TERMINAL }

## Запрос на открытие экрана меню.
##   overlay = false — сменить БАЗОВЫЙ экран (MAIN / INGAME / PAUSE /
##                     GAMEOVER / TERMINAL): открытый оверлей закрывается.
##   overlay = true  — открыть/закрыть экран ПОВЕРХ базового
##                     (настройки, статистика): повторный вызов закрывает.
signal menu_requested(type: Type, overlay: bool)
