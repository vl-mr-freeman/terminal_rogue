class_name TerminalRewardProfile extends Resource

@export_group("Category Weights")
@export_range(0.0, 1000.0, 0.01, "or_greater") var weapon_weight := 60.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var passive_weight := 25.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var active_weight := 15.0
@export_group("Weapon Rarity Weights")
@export_range(0.0, 1000.0, 0.01, "or_greater") var weapon_blue_weight := 55.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var weapon_purple_weight := 27.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var weapon_red_weight := 13.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var weapon_yellow_weight := 5.0

@export_group("Passive Rarity Weights")
@export_range(0.0, 1000.0, 0.01, "or_greater") var passive_blue_weight := 55.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var passive_purple_weight := 27.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var passive_red_weight := 13.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var passive_yellow_weight := 5.0

@export_group("Active Rarity Weights")
@export_range(0.0, 1000.0, 0.01, "or_greater") var active_blue_weight := 55.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var active_purple_weight := 27.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var active_red_weight := 13.0
@export_range(0.0, 1000.0, 0.01, "or_greater") var active_yellow_weight := 5.0


func _category_weights() -> Array[float]:
	return [weapon_weight, passive_weight, active_weight]


func _rarity_weights() -> Array:
	return [
		[weapon_blue_weight, weapon_purple_weight, weapon_red_weight, weapon_yellow_weight],
		[passive_blue_weight, passive_purple_weight, passive_red_weight, passive_yellow_weight],
		[active_blue_weight, active_purple_weight, active_red_weight, active_yellow_weight],
	]


func allows(entry: TerminalLootEntry) -> bool:
	return entry != null and entry.is_available() \
		and _positive(_category_weights()[entry.category]) \
		and _positive(_rarity_weights()[entry.category][entry.rarity.tier])


func choose(entries: Array[TerminalLootEntry]) -> TerminalLootEntry:
	var category_weights := _category_weights()
	var rarity_weights := _rarity_weights()
	var groups := [[], [], []]
	var weights := PackedFloat32Array([0.0, 0.0, 0.0])
	for entry in entries:
		if entry == null or not entry.is_available() or not _positive(rarity_weights[entry.category][entry.rarity.tier]):
			continue
		groups[entry.category].append(entry)
		weights[entry.category] = category_weights[entry.category]
	var group := _pick(weights)
	if group < 0:
		return null
	var tiers := [[], [], [], []]
	weights = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for entry in groups[group]:
		var tier: int = entry.rarity.tier
		tiers[tier].append(entry)
		weights[tier] = rarity_weights[group][tier]
	var tier := _pick(weights)
	if tier < 0:
		return null
	var item_weights := PackedFloat32Array()
	for entry in tiers[tier]:
		item_weights.append(entry.item_weight)
	var index := _pick(item_weights)
	return tiers[tier][index] as TerminalLootEntry if index >= 0 else null


static func _positive(weight: float) -> bool:
	return is_finite(weight) and weight > 0.0

static func _pick(weights: PackedFloat32Array) -> int:
	var total := 0.0
	for weight in weights:
		if _positive(weight):
			total += weight
	var roll := randf() * total
	var last := -1
	for index in weights.size():
		if not _positive(weights[index]):
			continue
		last = index
		roll -= weights[index]
		if roll < 0.0:
			return index
	return last
