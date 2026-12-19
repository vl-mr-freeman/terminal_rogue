class_name DamageSource
extends Area2D
## Универсальный источник урона (хитбокс). Подходит для всего, что может
## причинить вред актёрам: пули, гранаты (по площади), будущие ловушки,
## зоны поражения и т.п.
##
## Как работает: Area2D сам следит за пересечениями. При пересечении он
## находит в цели компонент ActorHealth (площадь цели, или одноимённый узел
## у тела/родителя) и вызывает его публичный API damage(...). ActorHealth —
## пассивный «хиртбокс»: он никого не детектит и ни о каких снарядах не знает.
##
## Снарядам (Bullet/Grenade) этот же узел даёт факт «попал» — сигнал hit:
## корень снаряда слушает его (или свои area_entered/body_entered) и
## исчезает/взрывается. Нанесение урона и утилизация снаряда — независимы.
##
## Пример ловушки (без единой строчки кода в самой ловушке):
##   Area2D с этим скриптом, collision_mask = слой «actor», damage = N.

## Урон нанесён цели (сработал damage у ActorHealth).
signal hit(target: ActorHealth)

@export_group("Damage")
@export_range(0.0, 1000.0, 0.5) var damage := 10.0
## Ниже которого здоровье нельзя опустить (1.0 — оставить цель едва живой).
@export_range(0.0, 1000.0, 0.5) var minimum_hp := 0.0
## Дошёл ли урон «по цепочке» до источника (для пассивок «за убийство»).
@export var allow_chain := true
## Наносить урон автоматически при пересечении. Выключи для зон с ручным
## запуском (взрыв гранаты вызывает burst() в нужный момент).
@export var auto_apply := true

## Атакующий (для killed/пассивок). Заполняет владелец снаряда.
var source: ActorHealth


func _ready() -> void:
		area_entered.connect(_on_area_entered)
		body_entered.connect(_on_body_entered)


## Разово нанести урон всем целям внутри зоны (взрыв по площади).
## Работает независимо от auto_apply: зону взрыва гранаты нельзя включать
## на всё время полёта, урон наносится только в момент detonate().
func burst() -> void:
		for area in get_overlapping_areas():
				_apply_to(_resolve_health(area))
		for body in get_overlapping_bodies():
				_apply_to(_resolve_health(body))


func _on_area_entered(area: Area2D) -> void:
		_try_damage(area)


func _on_body_entered(body: Node2D) -> void:
		_try_damage(body)


func _try_damage(node: Node2D) -> void:
		if not auto_apply:
				return
		_apply_to(_resolve_health(node))


func _apply_to(target: ActorHealth) -> void:
		if target == null or target.is_dead():
				return
		target.damage(damage, source, minimum_hp, allow_chain)
		hit.emit(target)


## ActorHealth может быть самим узлом-площадью либо узлом «ActorHealth»
## внутри тела/родителя (корень сцены актёра).
func _resolve_health(node: Node2D) -> ActorHealth:
		if node is ActorHealth:
				return node
		if node is Node and node.has_node("ActorHealth"):
				return node.get_node("ActorHealth") as ActorHealth
		var parent := node.get_parent()
		if parent and parent.has_node("ActorHealth"):
				return parent.get_node("ActorHealth") as ActorHealth
		return null
