class_name TerminalRarity extends Resource

@export_group("Display")
#@export var title: String = ""
#@export var color: Color = Color.WHITE
@export var backdrop: Texture2D
@export_group("Audio")
@export var drop_sound: AudioStream
@export_range(-1, 3) var tier := -1
