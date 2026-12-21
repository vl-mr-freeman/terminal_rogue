class_name ScoreFormat
extends RefCounted

const SUFFIXES := ["", "K", "M", "B", "T"]

static func score(value: int) -> String:
	if value < 10000:
		return "%04d" % value
	return _short(float(value))

static func bonus(value: int) -> String:
	if value < 10000:
		return str(value)
	return _short(float(value))

static func multiplier(value: float) -> String:
	return "x" + _trim(String.num(value, 2))

static func _short(value: float) -> String:
	var magnitude := 0
	while value >= 1000.0 and magnitude < SUFFIXES.size() - 1:
		value /= 1000.0
		magnitude += 1
	var digits := 2
	if value >= 100.0:
		digits = 0
	elif value >= 10.0:
		digits = 1
	return _trim(String.num(value, digits)) + SUFFIXES[magnitude]

static func _trim(number: String) -> String:
	if not number.contains("."):
		return number
	return number.rstrip("0").rstrip(".")
