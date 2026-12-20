extends Node

enum Type {NONE, MAIN, INGAME, PAUSE, SETTINGS, STATISTICS, GAMEOVER, TERMINAL}

signal menu_requested(type: Type, overlay: bool)
