extends Node2D

enum Type { NONE, MAIN, INGAME, PAUSE, SETTINGS, STATISTICS, GAMEOVER, TERMINAL }

signal menu_requested(type: Type)
