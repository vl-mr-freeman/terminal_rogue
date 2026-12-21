class_name PlayerNickname extends Label
const MAX_LENGTH := 16

var nickname: String:
	set(value):
		text = value.strip_edges().substr(0, MAX_LENGTH)
