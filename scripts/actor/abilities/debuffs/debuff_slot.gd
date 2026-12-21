class_name DebuffSlot extends Node

## Контейнер дебафов актёра (аналог PassiveSlot для пассивок).
## Все дочерние DebuffEffect привязываются к ActorHealth актёра при готовности.
## Логика каждого дебафа находится внутри его собственного класса:
## слот лишь хранит список, рассылает сигналы о состоянии и не содержит правил игры.

signal debuffs_changed(active: Array[DebuffEffect])

@onready var _actor_health: ActorHealth = $"../ActorHealth"


func _ready() -> void:
	for child in get_children():
		if child is DebuffEffect:
			var debuff := child as DebuffEffect
			debuff.debuff_started.connect(_on_debuff_state_changed)
			debuff.debuff_ended.connect(_on_debuff_state_changed)
			debuff.setup(_actor_health)
	debuffs_changed.emit(active_debuffs())


func debuffs() -> Array[DebuffEffect]:
	var result: Array[DebuffEffect] = []
	for child in get_children():
		if child is DebuffEffect and is_instance_valid(child):
			result.append(child as DebuffEffect)
	return result


func active_debuffs() -> Array[DebuffEffect]:
	var result: Array[DebuffEffect] = []
	for debuff in debuffs():
		if debuff.is_applied:
			result.append(debuff)
	return result


func has_active(debuff_type: Script) -> bool:
	for debuff in active_debuffs():
		if debuff.get_script() == debuff_type:
			return true
	return false


func _on_debuff_state_changed(_debuff: DebuffEffect) -> void:
	debuffs_changed.emit(active_debuffs())
