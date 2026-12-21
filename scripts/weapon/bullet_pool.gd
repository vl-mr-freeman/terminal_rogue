extends Node

const MAX_IDLE_PER_SCENE := 64

var _idle: Dictionary = {}

func acquire(scene: PackedScene) -> Node2D:
        var key := scene.resource_path
        var pool: Array = _idle.get(key, [])
        while not pool.is_empty():
                var node: Node2D = pool.pop_back()
                if is_instance_valid(node):
                        return node
        return scene.instantiate() as Node2D

func release(node: Node2D) -> void:
        if not is_instance_valid(node) or node.is_queued_for_deletion():
                return
        var key := str(node.get_meta(&"pool_key", node.scene_file_path))
        var parent := node.get_parent()
        if parent != null:
                parent.remove_child(node)
        var pool: Array = _idle.get(key, [])
        if pool.size() >= MAX_IDLE_PER_SCENE:
                node.free()
                return
        pool.append(node)
        _idle[key] = pool

func clear() -> void:
        for key in _idle.keys():
                for node in _idle[key]:
                        if is_instance_valid(node):
                                node.free()
        _idle.clear()
