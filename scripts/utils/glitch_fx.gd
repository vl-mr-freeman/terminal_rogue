class_name GlitchFx extends Node
## Реал-тайм глитч-анимации МИРА: проявление и испарение узлов в глитчах.
##
## Меню анимирует MenuScreen (у него свой внутренний драйвер); этот класс —
## для всего остального: игрок, враги, предметы, радиусы reveal слоёв карты.
## Ключевая особенность: анимация идёт по РЕАЛЬНОМУ времени (RealTime), а
## сам узел-драйвер работает при любой паузе (PROCESS_MODE_ALWAYS), поэтому
## эффект продолжается даже при Engine.time_scale = 0 и включённой паузе
## сцены — например, пока открыто меню паузы или menu_main.
##
## Материалы НЕ дублируются: актёры ведут свои материалы через GlitchEffector
## (он дублирует материал в _ready и держит на него ссылку), поэтому мы пишем
## uniform "materialize" прямо в материал узла — ссылки эффекторов остаются
## живыми. Узлы БЕЗ глитч-материала (тени, оружие на земле, пули) испаряются
## плавным alpha через modulate.a.
##
## Примеры:
##   GlitchFx.materialize(self, [player], 0.9)            # проявиться из глитчей
##   GlitchFx.evaporate(self, [scene], 1.0, [menu, gen])  # испариться в глитчи
##   GlitchFx.tween_real(self, 0.7, [{setter = _set_radius, from = 0.0, to = 1.0}])

signal finished

## Имя файла глитч-шейдера. В проекте две копии (shaders/ и assets/shaders/),
## поэтому совпадение проверяем по имени файла, а не по полному пути.
const GLITCH_SHADER_FILENAME := "rain_glitch.gdshader"
## Актуальная копия шейдера: ей подменяются материалы, чья копия шейдера
## не знает uniform time_override (замирают при паузе).
const GLITCH_SHADER_PATH := "res://shaders/rain_glitch.gdshader"

var _duration := 1.0
var _elapsed := 0.0
var _entries: Array[Dictionary] = []   # {mat | item | setter, from, to}


## Проявить узлы (и их поддеревья) из глитчей.
static func materialize(host: Node, roots: Array, duration: float) -> GlitchFx:
        return _spawn(host, roots, duration, 1.0, [])


## Испарить узлы (и их поддеревья) в глитчи. Поддеревья из skip не трогаем
## (например, меню со своей анимацией или TilemapGenerator, чьи слои ведёт
## reveal-радиус).
static func evaporate(host: Node, roots: Array, duration: float, skip: Array = []) -> GlitchFx:
        return _spawn(host, roots, duration, 0.0, skip)


## Реал-тайм tween произвольных значений (например, reveal_radius слоёв
## карты), который доезжает до конца даже при паузе и time_scale = 0.
## entries: массив {setter: Callable, from: float, to: float}.
static func tween_real(host: Node, duration: float, entries: Array) -> GlitchFx:
        var fx := GlitchFx.new()
        fx._duration = maxf(duration, 0.01)
        for e in entries:
                fx._entries.append({setter = e.setter, from = e.from, to = e.to})
        return fx._host(host)


static func _spawn(host: Node, roots: Array, duration: float, target: float, skip: Array) -> GlitchFx:
        var fx := GlitchFx.new()
        fx._duration = maxf(duration, 0.01)
        fx._collect(roots, target, skip)
        return fx._host(host)


## Подключить драйвер к дереву. Драйвер переживает паузу: PROCESS_MODE_ALWAYS.
func _host(host: Node) -> GlitchFx:
        process_mode = Node.PROCESS_MODE_ALWAYS
        if host != null and host.is_inside_tree():
                host.add_child(self)
        else:
                var tree := Engine.get_main_loop() as SceneTree
                if tree == null:
                        push_warning("GlitchFx: нет дерева сцены — анимация пропущена")
                        finished.emit.call_deferred()
                        return self
                tree.root.add_child.call_deferred(self)
        return self


func _process(_delta: float) -> void:
        _elapsed += RealTime.delta(self)
        var t := clampf(_elapsed / _duration, 0.0, 1.0)
        var eased := t * t * (3.0 - 2.0 * t)   # smoothstep — мягкий старт/финиш
        for e in _entries:
                var value := lerpf(e.from, e.to, eased)
                if e.has("setter"):
                        e.setter.call(value)
                elif e.has("mat"):
                        var mat: ShaderMaterial = e.mat
                        mat.set_shader_parameter(&"materialize", value)
                        # Старые копии шейдера не знают time_override — параметр просто
                        # сохранится и не помешает. Новым он даёт живой шум при паузе.
                        mat.set_shader_parameter(&"time_override", _elapsed)
                else:
                        (e.item as CanvasItem).modulate.a = value
        if t >= 1.0:
                _finish()
                finished.emit()
                queue_free()


## Конец анимации: сбрасываем time_override в -1.0 («использовать TIME»).
## Без этого на материалах актёров оставалось ЗАСТЫВШЕЕ время — их «простой»
## глитч и дождь умирали после первого же проявления/испарения.
func _finish() -> void:
        for e in _entries:
                if e.has("mat"):
                        (e.mat as ShaderMaterial).set_shader_parameter(&"time_override", -1.0)


# ════════════════════════════════════════════════════════════════════
#  СБОР ЦЕЛЕЙ
# ════════════════════════════════════════════════════════════════════

func _collect(roots: Array, target: float, skip: Array) -> void:
        # materialize: стартуем с 0 (невидимый), evaporate: с 1 (на месте).
        var initial := 1.0 - target
        var visited := {}
        var pending: Array[Node] = []
        for root in roots:
                if root is Node and is_instance_valid(root) and not _is_under(root, skip):
                        pending.append(root)

        while not pending.is_empty():
                var node: Node = pending.pop_back()
                for child in node.get_children():
                        pending.append(child)
                var item := node as CanvasItem
                if item == null:
                        continue
                if item is TileMapLayer:
                        continue  # слои карты ведёт reveal_radius, а не materialize
                if item.use_parent_material:
                        continue  # наследуют материал родителя — он уже в списке
                if _is_under(item, skip):
                        continue
                var id := item.get_instance_id()
                if visited.has(id):
                        continue
                visited[id] = true

                var mat := item.material as ShaderMaterial
                if mat != null and is_glitch_shader(mat) and has_uniform(mat.shader, &"materialize"):
                        ensure_shader_support(mat)
                        # Ставим стартовое значение СРАЗУ, до первого кадра, чтобы узел
                        # не мигнул «уже видимым» (при materialize) или не остался на
                        # кадр видимым (при evaporate).
                        mat.set_shader_parameter(&"materialize", initial)
                        _entries.append({mat = mat, from = initial, to = target})
                else:
                        item.modulate.a = initial
                        _entries.append({item = item, from = initial, to = target})


func _is_under(node: Node, skip: Array) -> bool:
        for s in skip:
                if s is Node and is_instance_valid(s) and (s == node or s.is_ancestor_of(node)):
                        return true
        return false


# ════════════════════════════════════════════════════════════════════
#  ПОМОЩНИКИ (используются и MenuScreen)
# ════════════════════════════════════════════════════════════════════

## Это материал глитч-шейдера? Совпадение по ИМЕНИ ФАЙЛА: в проекте две
## копии (res://shaders/ и res://assets/shaders/) — по полному пути
## половина материалов не распознавалась, и эффект не применялся.
static func is_glitch_shader(mat: ShaderMaterial) -> bool:
        var shader := mat.shader
        return shader != null and shader.resource_path.get_file() == GLITCH_SHADER_FILENAME


## Есть ли у шейдера uniform с таким именем (например, "materialize").
static func has_uniform(shader: Shader, uniform: StringName) -> bool:
        for u in shader.get_shader_uniform_list():
                if u.get("name") == uniform:
                        return true
        return false


## Гарантировать, что шейдер материала понимает time_override. Старые копии
## rain_glitch (например, необновлённая res://assets/shaders/) замирают при
## Engine.time_scale = 0 — «простой» глитч и дождь умирают на паузе. Если
## копия старая, шейдер материала подменяется на актуальный.
static func ensure_shader_support(mat: ShaderMaterial) -> void:
        if mat == null or mat.shader == null:
                return
        if has_uniform(mat.shader, &"time_override"):
                return
        var fixed := load(GLITCH_SHADER_PATH) as Shader
        if fixed != null and has_uniform(fixed, &"materialize") and has_uniform(fixed, &"time_override"):
                mat.shader = fixed
