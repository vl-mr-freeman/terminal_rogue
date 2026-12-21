class_name ActiveSlowTime extends ActiveEffect

const GROUP := &"NpcSlowTime"
@export_range(0.1, 1.0, 0.01) var npc_rate := 0.3

func try_start(actor: ActorMovement) -> bool:
	if actor.get_tree().has_group(GROUP):
		return false
	add_to_group(GROUP)
	return true

func finish() -> void:
	remove_from_group(GROUP)

static func rate(node: Node) -> float:
	var tree := node.get_tree()
	if tree:
		var effect := tree.get_first_node_in_group(GROUP) as ActiveSlowTime
		if effect:
			return effect.npc_rate
	return 1.0

static func actor_rate(node: Node) -> float:
	return rate(node) if node.is_in_group("Enemy") else 1.0
