extends Node2D
## Хил-пикап. Компонент здоровья актёра инкапсулирован: ищем ActorHealth
## в цели и вызываем его публичный API — никаких heal() на контроллерах.

@export var heal := 20

func _heal(target: Node2D) -> void:
	if not target.is_in_group("Player"):
		return
	var health := _find_health(target)
	if health and not health.is_dead():
		health.heal(heal)
		queue_free.call_deferred()

func _find_health(node: Node2D) -> ActorHealth:
	if node is ActorHealth:
		return node
	return node.get_node_or_null("ActorHealth") as ActorHealth

func _on_area_2d_collider_area_entered(area: Area2D) -> void:
	_heal(area.get_parent())

func _on_area_2d_collider_body_entered(body: Node2D) -> void:
	_heal(body)
