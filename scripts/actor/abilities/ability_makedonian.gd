class_name ActorAbility
extends Node2D
## Двойной ствол: на время действия активны последние два оружия.
## Зависимости — соседи по сцене актёра (ActorEquipment, ActorHealth),
## находятся по имени узла в _ready. Наружу — только сигналы;
## состояние экипировки меняет через публичный API ActorEquipment.

signal activated()
signal charge_changed(current: float, max: float)
## Фаза сменилась (активна / на перезарядке) — payload для пассивок и HUD.
signal phase_changed(active: bool, recharging: bool)

const MAX_CHARGE := 100.0

@export var duration := 5.0
@export var cooldown := 10.0

@onready var duration_timer := Timer.new()
@onready var cooldown_timer := Timer.new()

var _equipment: ActorEquipment
var _health: ActorHealth
var is_active := false
var can_use := true
var _current := MAX_CHARGE
var _temporary_weapon: Weapon


func _ready() -> void:
        _equipment = get_parent().get_node_or_null("ActorEquipment") as ActorEquipment
        _health = get_parent().get_node_or_null("ActorHealth") as ActorHealth
        if _health:
                _health.died.connect(_on_player_died)

        duration_timer.wait_time = duration / 100.0
        duration_timer.timeout.connect(_on_ability)
        add_child(duration_timer)

        cooldown_timer.wait_time = cooldown / 100.0
        cooldown_timer.timeout.connect(_on_cooldown)
        add_child(cooldown_timer)


func _exit_tree() -> void:
        _remove_temporary_weapon()


func activate() -> bool:
        if _equipment == null or is_active or !can_use or _equipment.weapon_count() < 1:
                return false

        if _equipment.weapon_count() == 1 and not _create_temporary_weapon():
                return false

        is_active = true
        can_use = false
        phase_changed.emit(is_active, is_recharging())
        activated.emit()

        _equipment.set_dual_fire(true)

        duration_timer.start()

        return true


func _create_temporary_weapon() -> bool:
        var weapons := _equipment.get_weapons()
        if weapons.is_empty():
                return false
        var original: Weapon = weapons.back()
        if not is_instance_valid(original) or original.scene_file_path.is_empty():
                return false
        var packed_weapon := load(original.scene_file_path) as PackedScene
        if packed_weapon == null:
                return false
        _temporary_weapon = packed_weapon.instantiate() as Weapon
        if _temporary_weapon == null:
                return false
        get_tree().current_scene.add_child(_temporary_weapon)
        _equipment.set_temporary_dual_weapon(_temporary_weapon)
        return true


func _remove_temporary_weapon() -> void:
        if is_instance_valid(_equipment):
                _equipment.clear_temporary_dual_weapon()
        elif is_instance_valid(_temporary_weapon):
                _temporary_weapon.queue_free()
        _temporary_weapon = null


func _on_player_died(_source: ActorHealth, _allow_chain: bool) -> void:
        if is_active:
                _end_ability()


func _end_ability() -> void:
        _equipment.set_dual_fire(false)
        _remove_temporary_weapon()
        is_active = false
        duration_timer.stop()
        if not cooldown_timer.is_stopped():
                cooldown_timer.stop()
        cooldown_timer.start()
        phase_changed.emit(is_active, is_recharging())


func _on_ability() -> void:
        _current -= 1.0
        if _current <= 0.0:
                if is_active:
                        is_active = false
                        _equipment.set_dual_fire(false)
                        _remove_temporary_weapon()
                        cooldown_timer.start()
                        duration_timer.stop()
                        phase_changed.emit(is_active, is_recharging())
        charge_changed.emit(_current, MAX_CHARGE)


func _on_cooldown() -> void:
        _current += 1.0
        if _current >= MAX_CHARGE:
                can_use = true
                cooldown_timer.stop()
                phase_changed.emit(is_active, is_recharging())
        charge_changed.emit(_current, MAX_CHARGE)


func get_charge() -> float:
        return _current


func is_dual_fire_active() -> bool:
        return is_active


func is_recharging() -> bool:
        return not is_active and not can_use
