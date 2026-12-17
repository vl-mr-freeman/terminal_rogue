class_name ActorAbility extends Node2D
## Двойной ствол: на время действия активны последние два оружия.
## Внешние события (заряд) излучает сам, состояние экипировки меняет
## только через публичный API ActorEquipment.

signal charge_changed(current: float, max: float)
signal phase_changed()

const MAX_CHARGE := 100.0

@export var duration := 5.0
@export var cooldown := 10.0
@export var equipment: ActorEquipment

@onready var duration_timer := Timer.new()
@onready var cooldown_timer := Timer.new()

var is_active := false
var can_use := true
var _current := MAX_CHARGE

func _ready() -> void:
        duration_timer.wait_time = duration / 100.0
        duration_timer.timeout.connect(_on_ability)
        add_child(duration_timer)

        cooldown_timer.wait_time = cooldown / 100.0
        cooldown_timer.timeout.connect(_on_cooldown)
        add_child(cooldown_timer)

func activate() -> bool:
        if is_active or !can_use or equipment.weapon_count() < 2:
                return false

        is_active = true
        can_use = false
        phase_changed.emit()

        equipment.set_dual_fire(true)

        duration_timer.start()

        return true

func _on_ability() -> void:
        _current -= 1.0
        if _current <= 0.0:
                if is_active:
                        equipment.set_dual_fire(false)
                        cooldown_timer.start()
                is_active = false
                duration_timer.stop()
                phase_changed.emit()
        charge_changed.emit(_current, MAX_CHARGE)

func _on_cooldown() -> void:
        _current += 1.0
        if _current >= MAX_CHARGE:
                can_use = true
                cooldown_timer.stop()
                phase_changed.emit()
        charge_changed.emit(_current, MAX_CHARGE)

func get_charge() -> float:
        return _current

func is_dual_fire_active() -> bool:
        return is_active

func is_recharging() -> bool:
        return not is_active and not can_use
