class_name TerminalLootEntry extends Resource
## Одна строка таблицы выпадения терминала. Экземпляры создаются в инспекторе
## терминала (loot_table) — на каждое оружие/предмет отдельный элемент:
## сцена, которая заспавнится при выборе, иконка для ячейки колеса,
## вероятность выпадения, редкость (задник слота) и звук выпадения.
## Редкость привязана к конкретному предмету: создайте один TerminalRarity
## на уровень (синяя/фиолетовая/красная/жёлтая) и назначьте его всем
## предметам этого уровня.

@export_group("Content")
## Сцена предмета (например, weapon mp5.tscn или heal.tscn), спавнится
## рядом с терминалом после нажатия Select.
@export var scene: PackedScene
## Иконка предмета, отображается в ячейке колеса.
@export var icon: Texture2D

@export_group("Roll")
## Относительный вес предмета внутри его категории и редкости.
@export_range(0.0, 1000.0, 0.01) var item_weight: float = 1.0
## Редкость этого предмета: задник слота в меню (рисуется между рамкой
## слота и иконкой предмета).
@export var rarity: TerminalRarity
enum Category { WEAPON, PASSIVE, ACTIVE }
@export var category: Category = Category.WEAPON
@export var reward_id: String
@export var enabled := true

func is_available() -> bool:
	if not enabled or not is_finite(item_weight) or item_weight <= 0.0 or icon == null or rarity == null or reward_id.is_empty():
		return false
	if category < 0 or category > Category.ACTIVE or rarity.tier < 0 or rarity.tier >= 4:
		return false
	return category != Category.WEAPON or scene != null
