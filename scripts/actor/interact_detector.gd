class_name InteractDetector extends ActorDetector

signal interaction_failed

var _highlighted: Node = null


func _ready() -> void:
		super._ready()
		nearest_target_changed.connect(_on_nearest_changed)


func _on_nearest_changed(target: Node2D) -> void:
		# Подсветка могла указывать на уже освобождённый объект (например,
		# подобранное оружие): перед передачей в _apply_highlight сбрасываем
		# ссылку, иначе параметр "Node" упадёт с "previously freed".
		if _highlighted != null and not is_instance_valid(_highlighted):
				_highlighted = null
		_apply_highlight(_highlighted, false)
		_highlighted = _interactable_for(target)
		_apply_highlight(_highlighted, true)


func on_interact_pressed() -> void:
		if not try_interact():
				interaction_failed.emit()


func try_interact() -> bool:
		var interactable := _interactable_for(nearest_target)
		if interactable == null:
				return false
		interactable.call("interact")
		return true


func _interactable_for(target: Node2D) -> Node:
		if target == null or not is_instance_valid(target):
				return null
		if target.has_method("interact"):
				return target
		var parent := target.get_parent()
		if parent != null and parent.has_method("interact"):
				return parent
		return null


## target без типа: освобождённый объект нельзя передать в параметр с типом
## Node (парсер падает до проверки is_instance_valid внутри функции).
func _apply_highlight(target, enabled: bool) -> void:
		if target != null and is_instance_valid(target) and "highlighted" in target:
				target.set("highlighted", enabled)
