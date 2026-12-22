class_name PassiveSpeedBoost extends PassiveEffect

## Пассивка 01 «Ускорение»: скорость передвижения, темп стрельбы
## и скорость перезарядки увеличены на speed_bonus (по умолчанию +20%).

@export_range(0.0, 2.0, 0.01) var speed_bonus := 0.2


func _bind() -> void:
	speed_multiplier_changed.emit(1.0 + speed_bonus)
	weapon_speed_multiplier_changed.emit(1.0 + speed_bonus)
