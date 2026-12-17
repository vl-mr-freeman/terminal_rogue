class_name TerminalRarity extends Resource
## Уровень редкости предмета в терминале. Ресурс создается один раз на
## уровень (синяя/фиолетовая/красная/жёлтая) и назначается прямо в
## TerminalLootEntry.rarity нужным предметам.
## Задник редкости рисуется в слоте колеса между рамкой слота и иконкой.

@export_group("Display")
## Название уровня (для инспектора/логов, на игру не влияет).
@export var title: String = ""
## Цвет подложки задника (тонировка backdrop-спрайта; WHITE — без тонировки).
@export var color: Color = Color.WHITE
## Спрайт задника редкости (рисуется за предметом, но перед рамкой слота).
## Если не задан — задник не рисуется.
@export var backdrop: Texture2D

@export_group("Audio")
## Звук выпадения при выборе именно этого предмета (проигрывается
## при подтверждении Select, у каждого предмета свой).
@export var drop_sound: AudioStream
@export_range(-1, 3) var tier := -1
