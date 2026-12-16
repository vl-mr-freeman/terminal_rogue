class_name RealTime
extends RefCounted
## Помощник для анимаций, которые НЕ должны зависеть от Engine.time_scale
## и от паузы сцены (меню, эффекты при замороженной игре и т.п.).
##
## Engine.time_scale масштабирует и delta в _process, и шейдерное TIME:
## при time_scale = 0 всё замирает. RealTime.delta() считает реальное
## время по системным таймерам, поэтому анимация идёт всегда.

const META_KEY := &"_real_time_last_usec"
const MAX_DELTA := 0.1


## Реальная дельта (в секундах) с прошлого вызова для данного узла.
## Первый вызов возвращает 0.0. Дельта ограничена сверху MAX_DELTA,
## чтобы после лагов/фризов анимация не «прыгала».
static func delta(node: Node) -> float:
        var now := Time.get_ticks_usec()
        var last: int = node.get_meta(META_KEY, now)
        node.set_meta(META_KEY, now)
        return clampf(float(now - last) / 1_000_000.0, 0.0, MAX_DELTA)
