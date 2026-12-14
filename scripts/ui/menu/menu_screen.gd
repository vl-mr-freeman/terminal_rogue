class_name MenuScreen extends Control

@onready var _canvas_layer: CanvasLayer = $"CanvasLayer"

func set_visibility(value: bool) -> void:
	self._canvas_layer.visible = value
