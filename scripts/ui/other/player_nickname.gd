class_name PlayerNickname extends Label
## Отдельный компонент «ник игрока» для строк таблицы рекордов.
##
## Инкапсулирует правила отображения ника в одном месте: обрезка до лимита,
## никакого форматирования поверх. Остальные части строки (рамка, место,
## счёт) его не трогают — они знают только set_nickname().
##
## Ник — чистое отображение: смена ника в menu_settings не влияет на
## постоянный device_id игрока (см. LeaderboardClient).

const MAX_LENGTH := 16

func set_nickname(value: String) -> void:
        text = value.strip_edges().substr(0, MAX_LENGTH)
