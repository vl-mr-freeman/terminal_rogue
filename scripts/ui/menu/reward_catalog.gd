class_name RewardCatalog extends RefCounted

const WEAPON_IDS: Array[String] = [
	"autogun", "coilgun", "launcher", "mp5", "p90", "pioner",
	"rifle", "shotgun", "smg", "snipe", "uzi", "viper",
]

const PASSIVE_IDS: Array[String] = ["01", "02", "03", "04", "05", "06", "07"]

static func build_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for weapon_id in WEAPON_IDS:
		items.append({
			"id": "weapon:%s" % weapon_id,
			"kind": "weapon",
			"scene": "res://scenes/weapon/%s.tscn" % weapon_id,
			"texture": load("res://assets/sprites/weapon/%s.png" % weapon_id),
		})
	for passive_id in PASSIVE_IDS:
		items.append({
			"id": "passive:%s" % passive_id,
			"kind": "passive",
			"passive_id": passive_id,
			"texture": load("res://assets/sprites/abilities/passive_%s.png" % passive_id),
		})
	return items
