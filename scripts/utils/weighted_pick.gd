class_name WeightedPick
extends RefCounted


static func pick(items: Array, weight_of: Callable, rng: RandomNumberGenerator = null) -> Variant:
	if items.is_empty():
		return null
	var weights := PackedFloat32Array()
	var total := 0.0
	for item in items:
		var weight := float(weight_of.call(item))
		if not is_finite(weight) or weight < 0.0:
			weight = 0.0
		weights.append(weight)
		total += weight
	if total <= 0.0:
		return _fallback(items, rng)
	var roll := (rng.randf() if rng != null else randf()) * total
	for i in items.size():
		roll -= weights[i]
		if roll < 0.0:
			return items[i]
	return items[items.size() - 1]


static func _fallback(items: Array, rng: RandomNumberGenerator) -> Variant:
	if rng != null:
		return items[rng.randi() % items.size()]
	return items.pick_random()
