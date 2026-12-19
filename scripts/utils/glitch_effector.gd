class_name GlitchEffector
extends Node2D
## Глитч-эффект материала узла, НА КОТОРОМ висит скрипт (AnimatedSprite2D,
## Sprite2D щита и т.п.). Дублирует материал в _ready и ведёт его сам.
##
## Модель интенсивности:
##   база (baseline) — «настоящий уровень» показателя: чем меньше
##                     здоровья/брони, тем сильнее постоянный глитч;
##   спайк (spike)   — временная просадка/всплеск поверх базы: при уроне
##                     и при хиле эффект кратко усиливается, а затем сам
##                     возвращается к текущему базовому уровню;
##   частые попадания складываются (накопленный спайк ещё не затух —
##                     эффект сильнее), спайк плавно распадается со временем.
##
## Базу и спайки задаёт соединение сигналов ActorHealth в сцене ([connection])
## на методы ниже; нормировка делается по компоненту ActorHealth соседа
## (поиск по имени узла «ActorHealth» — тот же договор, что у DamageSource).
## Про appear/disappear — проявление и испарение узла (uniform materialize),
## их вызывают жизненный цикл врага и ShieldView.

@export_group("Baseline (постоянный уровень по состоянию)")
@export_range(0.0, 1.0, 0.01) var rest_intensity_max := 0.5
@export_range(0.0, 1.0, 0.01) var rest_intensity_min := 0.0

@export_group("Spike (временный всплеск при уроне/хиле)")
@export_range(0.0, 2.0, 0.01) var spike_gain := 1.0
@export_range(0.0, 2.0, 0.01) var spike_limit := 1.0
@export_range(0.1, 10.0, 0.1) var spike_decay_speed := 2.5

@export_group("Motion")
@export_range(0.5, 30.0, 0.1) var rise_speed := 8.0
@export_range(0.1, 10.0, 0.1) var settle_speed := 1.5

@export_group("Materialize (появление/исчезновение узла)")
## Прятать узел после disappear (для щита: брони нет — щит скрыт).
@export var hide_on_disappear := false

var _mat: ShaderMaterial
var _baseline := 0.0
var _spike := 0.0
var _current := 0.0
var _materialize_tween: Tween
var _health: ActorHealth


func _ready() -> void:
        if material is ShaderMaterial:
                _mat = material.duplicate()
                material = _mat
        _current = _baseline
        _apply_intensity()


# ════════════ Реакции на сигналы ActorHealth (соединяются в сцене) ════════════

## ActorHealth.health_changed → база под текущее здоровье.
func set_health_baseline(current: float, max: float) -> void:
        set_baseline(current / maxf(max, 0.001))


## ActorHealth.protection_changed → база под текущую броню.
func set_protection_baseline(current: float, max: float) -> void:
        set_baseline(current / maxf(max, 0.001))


## ActorHealth.damaged → всплеск глитча (частые попадания складываются).
func spike_from_damage(amount: float, _protection_absorbed: float) -> void:
        spike(amount / _reference_max())


## ActorHealth.healed → всплеск глитча, приходит к текущей базе.
func spike_from_heal(health_amount: float, _protection_amount: float) -> void:
        spike(health_amount / _reference_max())


## Обновить «настоящий уровень» (ratio = current / max показателя).
func set_baseline(ratio: float) -> void:
        _baseline = lerpf(rest_intensity_max, rest_intensity_min, clampf(ratio, 0.0, 1.0))


## Временный всплеск. strength нормирован вызывающим (amount / max показателя),
## либо 1.0 для фиксированного всплеска.
func spike(strength: float = 1.0) -> void:
        _spike = minf(spike_limit, _spike + maxf(strength, 0.0) * spike_gain)


## Проявиться из глитчей (materialize 0 → 1).
func appear(duration: float = 1.0) -> Tween:
        _kill_materialize_tween()
        visible = true
        _materialize_tween = create_tween()
        _materialize_tween.tween_method(_set_materialize, 0.0, 1.0, duration) \
                .set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
        return _materialize_tween


## Испариться в глитчи (materialize 1 → 0); с hide_on_disappear ещё и скрыться.
func disappear(duration: float = 1.0) -> Tween:
        _kill_materialize_tween()
        _materialize_tween = create_tween()
        _materialize_tween.tween_method(_set_materialize, 1.0, 0.0, duration) \
                .set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
        if hide_on_disappear:
                _materialize_tween.tween_callback(hide)
        return _materialize_tween


## Показать узел и проявить из глитчей (восстановление щита и т.п.).
func show_and_appear(duration: float = 1.0) -> Tween:
        return appear(duration)


func _process(delta: float) -> void:
        if _spike > 0.0:
                _spike = maxf(0.0, _spike - spike_decay_speed * delta)
        var target := minf(_baseline + _spike, 1.0)
        var speed := rise_speed if target > _current else settle_speed
        _current = move_toward(_current, target, speed * delta)
        _apply_intensity()


func _apply_intensity() -> void:
        if _mat:
                _mat.set_shader_parameter("glitch_intensity", _current)


func _set_materialize(value: float) -> void:
        if _mat:
                _mat.set_shader_parameter("materialize", value)


func _kill_materialize_tween() -> void:
        if _materialize_tween and _materialize_tween.is_valid():
                _materialize_tween.kill()


## Компонент ActorHealth соседа (корень сцены актёра). Кеш + перевыбор,
## если узел ушёл из дерева.
func _get_health() -> ActorHealth:
        if _health == null or not is_instance_valid(_health) or not _health.is_inside_tree():
                var parent := get_parent()
                if parent:
                        _health = parent.get_node_or_null("ActorHealth") as ActorHealth
                else:
                        _health = null
        return _health


## Максимум показателя, по которому нормируются спайки. Базовый эффектор
## живёт от здоровья; ShieldView перекрывает методом под броню.
func _reference_max() -> float:
        var health := _get_health()
        return maxf(health.health_max, 0.001) if health else 1.0
