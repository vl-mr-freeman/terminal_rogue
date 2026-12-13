class_name StatisticsMenu extends Control

@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

func set_visibility(visible: bool) -> void:
	_canvas_layer.visible = visible

func switch_visibility() -> void:
	_canvas_layer.visible = !_canvas_layer.visible

func _ready() -> void:
	pass
