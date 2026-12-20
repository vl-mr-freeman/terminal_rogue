class_name RealTime extends RefCounted

const META_KEY := &"_real_time_last_usec"
const MAX_DELTA := 0.1

static func delta(node: Node) -> float:
        var now := Time.get_ticks_usec()
        var last: int = node.get_meta(META_KEY, now)
        node.set_meta(META_KEY, now)
        return clampf(float(now - last) / 1_000_000.0, 0.0, MAX_DELTA)
