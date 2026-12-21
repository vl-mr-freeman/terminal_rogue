class_name GlitchFx extends Node

signal finished
const GLITCH_SHADER_FILENAME := "rain_glitch.gdshader"
const GLITCH_SHADER_PATH := "res://assets/shaders/rain_glitch.gdshader"

var _duration := 1.0
var _elapsed := 0.0
var _entries: Array[Dictionary] = []


static func materialize(host: Node, roots: Array, duration: float) -> GlitchFx:
	return _spawn(host, roots, duration, 1.0, [])


static func evaporate(host: Node, roots: Array, duration: float, skip: Array = []) -> GlitchFx:
	return _spawn(host, roots, duration, 0.0, skip)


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


func _host(host: Node) -> GlitchFx:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if host != null and host.is_inside_tree():
		host.add_child(self)
	else:
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null:
			push_warning("GlitchFx: no scene tree available, animation skipped")
			finished.emit.call_deferred()
			return self
		tree.root.add_child.call_deferred(self)
	return self


func _process(_delta: float) -> void:
	_elapsed += RealTime.delta(self)
	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	var eased := t * t * (3.0 - 2.0 * t)
	for e in _entries:
		var value := lerpf(e.from, e.to, eased)
		if e.has("setter"):
			if not e.setter.is_valid():
				continue
			e.setter.call(value)
		elif e.has("mat"):
			var mat: ShaderMaterial = e.mat
			mat.set_shader_parameter(&"materialize", value)
			mat.set_shader_parameter(&"time_override", _elapsed)
		elif e.has("item"):
			var raw: Variant = e.get("item")
			if raw == null or not is_instance_valid(raw):
				continue
			var item := raw as CanvasItem
			if item == null:
				continue
			item.modulate.a = value
	if t >= 1.0:
		_finish()
		finished.emit()
		queue_free()


func _finish() -> void:
	for e in _entries:
		if e.has("mat"):
			(e.mat as ShaderMaterial).set_shader_parameter(&"time_override", -1.0)


func _collect(roots: Array, target: float, skip: Array) -> void:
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
			continue
		if item.use_parent_material:
			continue
		if _is_under(item, skip):
			continue
		var id := item.get_instance_id()
		if visited.has(id):
			continue
		visited[id] = true
		var mat := item.material as ShaderMaterial
		if mat != null and is_glitch_shader(mat) and has_uniform(mat.shader, &"materialize"):
			ensure_shader_support(mat)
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


static func is_glitch_shader(mat: ShaderMaterial) -> bool:
	var shader := mat.shader
	return shader != null and shader.resource_path.get_file() == GLITCH_SHADER_FILENAME


static func has_uniform(shader: Shader, uniform: StringName) -> bool:
	for u in shader.get_shader_uniform_list():
		if u.get("name") == uniform:
			return true
	return false


static func ensure_shader_support(mat: ShaderMaterial) -> void:
	if mat == null or mat.shader == null:
		return
	if has_uniform(mat.shader, &"time_override"):
		return
	var fixed := load(GLITCH_SHADER_PATH) as Shader
	if fixed != null and has_uniform(fixed, &"materialize") and has_uniform(fixed, &"time_override"):
		mat.shader = fixed
