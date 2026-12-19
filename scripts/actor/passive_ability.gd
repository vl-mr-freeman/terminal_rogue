class_name PassiveAbility
extends Node
## Пассивные способности. Зависимости — соседи по сцене актёра
## (ActorHealth, ActorEquipment, ActorAbility), находятся по имени узла
## в _ready; никаких @export-ссылок на компоненты. Изменения множителей и
## просьбы наружу — только сигналами (получателей соединяет сцена через
## [connection]: движение, здоровье, щит).
##
## Собственное состояние (здоровье, броня, фаза способности) компонент ведёт
## локально из сигналов ActorHealth / ActorAbility.

signal passive_changed(passive_id: String, active: bool)
## Новый множитель скорости (в движение и в оружие).
signal speed_multiplier_changed(multiplier: float)
## Новые множители урона.
signal outgoing_multiplier_changed(multiplier: float)
signal incoming_multiplier_changed(multiplier: float)
## Просьба полечить игрока (вампиризм, щит за убийство) — получатель
## соединяется сценой ([connection] → ActorHealth.heal).
signal heal_requested(health_amount: float, protection_amount: float)
## Щит только что восстановился из нуля — показать эффект.
signal shield_restored()

@export_group("Balance")
@export_range(0.0, 2.0, 0.01) var fixed_speed_bonus := 0.2
@export_range(0.0, 1.0, 0.01) var vampirism_max_health_ratio := 0.05
@export_range(0.0, 1.0, 0.01) var shield_kill_restore_ratio := 0.08
@export_range(0.0, 1.0, 0.01) var explosion_chance := 0.25
@export_range(0.0, 500.0, 1.0) var explosion_radius := 80.0
@export_range(0.0, 500.0, 1.0) var explosion_enemy_damage := 30.0
@export_range(0.0, 500.0, 1.0) var explosion_player_damage := 10.0
@export_range(0.0, 2.0, 0.01) var missing_health_speed_bonus := 0.4
@export_range(0.0, 2.0, 0.01) var outgoing_damage_bonus := 0.4
@export_range(0.0, 2.0, 0.01) var incoming_damage_bonus := 0.2
@export_range(0.0, 1.0, 0.01) var cooldown_damage_reduction := 0.25

var current_passive_id := ""

var _health: ActorHealth
var _equipment: ActorEquipment
var _ability: ActorAbility
var _last_active := false
var _last_id := ""
var _owned_weapons: Array[Weapon] = []
var _applied_weapons: Array[Weapon] = []

# Локальная копия состояния актёра (приходит сигналами, см. setup).
var _health_current := 1.0
var _health_current_max := 1.0
var _protection_current := 0.0
var _protection_current_max := 0.0
var _ability_active := false
var _ability_recharging := false


## Подписка на компоненты сцены (соседи по именам узлов) + стартовое
## локальное состояние.
func _ready() -> void:
        _health = get_parent().get_node_or_null("ActorHealth") as ActorHealth
        _equipment = get_parent().get_node_or_null("ActorEquipment") as ActorEquipment
        _ability = get_parent().get_node_or_null("ActorAbility") as ActorAbility

        if _health:
                _health.health_changed.connect(_on_health_state)
                _health.protection_changed.connect(_on_protection_state)
                _health.damaged.connect(_on_damage)
                _health.died.connect(_on_player_died)
                _health.killed.connect(_on_enemy_killed)
        if _equipment:
                _equipment.weapons_changed.connect(_on_weapons_changed)
        if _ability:
                _ability.phase_changed.connect(_on_ability_phase)

        if _health:
                _health_current = _health.health
                _health_current_max = _health.health_max
                _protection_current = _health.protection
                _protection_current_max = _health.protection_max
        if _equipment:
                _owned_weapons = _equipment.get_current_weapons()

        # Движение слушает speed_multiplier_changed через соединение в сцене;
        # сразу отдаём базу.
        speed_multiplier_changed.emit(1.0)
        _refresh_modifiers()


func apply_passive(passive_id: String) -> bool:
        if is_dead() or passive_id not in RewardCatalog.PASSIVE_IDS:
                return false
        current_passive_id = passive_id
        _refresh_modifiers()
        return true


func clear_passive() -> void:
        current_passive_id = ""
        _refresh_modifiers()


func is_effect_active() -> bool:
        if is_dead() or current_passive_id.is_empty():
                return false
        if current_passive_id == "07":
                return _ability_recharging
        return _ability_active


func is_dead() -> bool:
        return _health_current <= 0.0


func get_outgoing_damage_multiplier() -> float:
        return 1.0 + outgoing_damage_bonus if current_passive_id == "06" and is_effect_active() else 1.0


func get_incoming_damage_multiplier() -> float:
        if current_passive_id == "06" and is_effect_active():
                return 1.0 + incoming_damage_bonus
        if current_passive_id == "07" and is_effect_active():
                return 1.0 - cooldown_damage_reduction
        return 1.0


func _on_enemy_killed(enemy: ActorHealth, can_trigger_explosion: bool) -> void:
        if not enemy.is_in_group("Enemy") or not is_effect_active():
                return
        match current_passive_id:
                "02":
                        if _health_current < _health_current_max:
                                heal_requested.emit(_health_current_max * vampirism_max_health_ratio, 0.0)
                "03":
                        if _protection_current < _protection_current_max:
                                var depleted := _protection_current <= 0.0
                                heal_requested.emit(0.0, _protection_current_max * shield_kill_restore_ratio)
                                if depleted:
                                        shield_restored.emit()
                "04":
                        if can_trigger_explosion and randf() < explosion_chance:
                                _detonate(enemy)


func _detonate(origin: ActorHealth) -> void:
        var center := origin.global_position
        _show_explosion(center)
        for target in get_tree().get_nodes_in_group("Enemy"):
                if target is ActorHealth and target != origin and target.global_position.distance_to(center) <= explosion_radius:
                        target.damage(explosion_enemy_damage, _health, 0.0, false)
        if _health.global_position.distance_to(center) <= explosion_radius:
                _health.damage(explosion_player_damage, null, 1.0, false)


func _show_explosion(center: Vector2) -> void:
        var world := get_tree().current_scene
        var sheet := load("res://assets/sprites/effects/passive_explosion.png") as Texture2D
        if world == null or sheet == null:
                return
        var effect := Sprite2D.new()
        effect.texture = sheet
        effect.hframes = 4
        effect.vframes = 3
        world.add_child(effect)
        effect.global_position = center
        var animation := effect.create_tween()
        for frame in range(1, 12):
                animation.tween_interval(0.03)
                animation.tween_callback(effect.set_frame.bind(frame))
        animation.tween_interval(0.03)
        animation.tween_callback(effect.queue_free)


func _refresh_modifiers() -> void:
        var active := is_effect_active()
        var health_ratio := clampf(_health_current / maxf(_health_current_max, 0.001), 0.0, 1.0)
        var speed_multiplier := 1.0
        if active and current_passive_id == "01":
                speed_multiplier += fixed_speed_bonus
        elif active and current_passive_id == "05":
                speed_multiplier += missing_health_speed_bonus * (1.0 - health_ratio)

        speed_multiplier_changed.emit(speed_multiplier)
        outgoing_multiplier_changed.emit(get_outgoing_damage_multiplier())
        incoming_multiplier_changed.emit(get_incoming_damage_multiplier())

        # Скорость перезарядки — на оружие (внешние сущности, не компоненты сцены).
        for weapon in _applied_weapons:
                if is_instance_valid(weapon) and not _owned_weapons.has(weapon):
                        weapon.set_speed_multiplier(1.0)
        _applied_weapons.clear()
        for weapon in _owned_weapons:
                weapon.set_speed_multiplier(speed_multiplier)
                _applied_weapons.append(weapon)

        if active != _last_active or current_passive_id != _last_id:
                _last_active = active
                _last_id = current_passive_id
                passive_changed.emit(current_passive_id, active)


func _on_health_state(current: float, max: float) -> void:
        _health_current = current
        _health_current_max = max
        _refresh_modifiers()


func _on_protection_state(current: float, max: float) -> void:
        _protection_current = current
        _protection_current_max = max


func _on_weapons_changed(active_weapons: Array[Weapon]) -> void:
        _owned_weapons = active_weapons
        _refresh_modifiers()


func _on_ability_phase(active: bool, recharging: bool) -> void:
        _ability_active = active
        _ability_recharging = recharging
        _refresh_modifiers()


func _on_damage(_amount: float, _protection_absorbed: float) -> void:
        if current_passive_id == "05":
                _refresh_modifiers()


func _on_player_died(_source: ActorHealth, _allow_chain: bool) -> void:
        _health_current = 0.0
        clear_passive()
