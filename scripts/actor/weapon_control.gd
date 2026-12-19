class_name WeaponControl
extends Node2D
## Боевой кластер актёра: прицеливание и огонь. Сам не читает ввод и не
## знает про навигацию/детекторы — факты приходят сигналами, соединёнными
## В СЦЕНЕ ([connection]); наружу отдаёт только сигналы.
##
## ВАЖНО: наследуется именно от Node2D, а не от Node — внутри нужны
## global_position (перевод мировой позиции цели в относительную).
##
## Прицел: ближайшая цель (aim-детектор) либо резервное направление
## (движение/навигация). Огонь: стреляет каждый физический кадр, пока
## _firing; у Weapon свой кулдаун, так что частота остаётся корректной.
##
## Политика огня:
##   require_aim_target = true  — стрелять только когда есть цель (враги);
##   set_firing()               — внешняя заявка «хочу стрелять» (ввод
##                                игрока или политика врага);
##   enable_fire/disable_fire   — гейт жизненного цикла (спавн/смерть).
## Источник снарядов (ActorHealth — для зачтения убийств) ищется у соседа
## сцены по имени «ActorHealth».

## Прицел поменялся (позиция цели относительно актёра или резервное направление).
signal aim_target_changed(target_position: Vector2)

@export_group("Fire policy")
## Стрелять только при наличии цели в прицеле (враги).
@export var require_aim_target := false
## Разрешён ли огонь (гейт жизненного цикла: у врага выключается до спавна
## и на смерть через enable_fire/disable_fire).
@export var fire_enabled := true
## Вибрация устройства при выстреле (глобальный отклик, у игрока включена).
@export var haptic_feedback := false

var _health_source: ActorHealth
var _weapons: Array[Weapon] = []
var _aim_target: Node2D
var _fallback_direction := Vector2.ZERO
var _firing := false


func _ready() -> void:
        # Кто «стреляет» — источник снарядов (сосед по сцене актёра).
        _health_source = get_parent().get_node_or_null("ActorHealth") as ActorHealth


func set_weapons(weapons: Array[Weapon]) -> void:
        _weapons = weapons


func set_aim_target(target: Node2D) -> void:
        _aim_target = target


func set_fallback_direction(direction: Vector2) -> void:
        _fallback_direction = direction


func set_firing(active: bool) -> void:
        _firing = active


## Реакция на смену ближайшей цели (враг): есть цель — вести огонь,
## нет — перестать. У игрока прицел на огонь не влияет.
func on_aim_target_changed(target: Node2D) -> void:
        set_aim_target(target)
        if require_aim_target:
                set_firing(target != null and is_instance_valid(target))


## Гейт жизненного цикла: разрешить огонь (пересчитав заявку по цели).
func enable_fire() -> void:
        fire_enabled = true
        if require_aim_target:
                set_firing(_aim_target != null and is_instance_valid(_aim_target))


## Гейт жизненного цикла: запретить огонь и снять текущую заявку.
func disable_fire() -> void:
        fire_enabled = false
        set_firing(false)


func _physics_process(_delta: float) -> void:
        var target_position := _fallback_direction
        if _aim_target != null and is_instance_valid(_aim_target) and _aim_target.is_inside_tree():
                target_position = _aim_target.global_position - global_position
        aim_target_changed.emit(target_position)

        if not _firing or not fire_enabled or _weapons.is_empty():
                return
        if require_aim_target and \
                        (_aim_target == null or not is_instance_valid(_aim_target) or not _aim_target.is_inside_tree()):
                return
        for weapon in _weapons:
                if not is_instance_valid(weapon):
                        continue
                var bullets_count := weapon.shoot(_health_source)
                if bullets_count > 0 and haptic_feedback:
                        Input.vibrate_handheld(
                                weapon.fire_rate * 100 * SaveLoad.get_vibration_strength(),
                                clampf(weapon.fire_rate * bullets_count, 0.1, 1.0) * SaveLoad.get_vibration_strength()
                        )
