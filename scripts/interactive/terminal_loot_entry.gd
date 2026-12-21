class_name TerminalLootEntry extends Resource

@export_group("Content")
@export var scene: PackedScene
@export var active_scene: PackedScene
@export var passive_scene: PackedScene
@export var icon: Texture2D
@export_group("Roll")
@export_range(0.0, 1000.0, 0.01) var item_weight: float = 1.0
@export var rarity: TerminalRarity

enum Result { INVALID, REPEAT, GRANTED }

enum Category { WEAPON, PASSIVE, ACTIVE }

@export var category: Category = Category.WEAPON
@export var reward_id: String
@export var enabled := true


func is_available() -> bool:
	if (
		not enabled
		or not is_finite(item_weight)
		or item_weight <= 0.0
		or icon == null
		or rarity == null
		or reward_id.is_empty()
	):
		return false
	if category < 0 or category > Category.ACTIVE or rarity.tier < 0 or rarity.tier >= 4:
		return false
	if category == Category.WEAPON:
		return scene != null
	if category == Category.PASSIVE:
		return passive_scene != null
	return active_scene != null
