class_name Terminal extends Node2D

var _offered_ids: Array[String] = []
var _reward_claimed := false


func interact() -> void:
	if _reward_claimed:
		return
	var terminal_menu := get_tree().get_first_node_in_group("TerminalMenu") as TerminalMenu
	if terminal_menu == null:
		push_error("TerminalMenu не найден в активной сцене")
		return
	terminal_menu.open_for_terminal(self)


func has_offered(item_id: String) -> bool:
	return _offered_ids.has(item_id)


func record_offer(item_id: String) -> void:
	if not _offered_ids.has(item_id):
		_offered_ids.append(item_id)


func is_reward_claimed() -> bool:
	return _reward_claimed


func claim_reward() -> void:
	_reward_claimed = true
