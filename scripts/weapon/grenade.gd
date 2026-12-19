class_name Grenade extends Bullet

@onready var expolision_area := $"Area2D (Explosion)"

func _on_damage(_damaged: Node2D) -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	for area in expolision_area.get_overlapping_areas():
		_apply_hit(area)
	for body in expolision_area.get_overlapping_bodies():
		_apply_hit(body)

func _on_area_2d_collider_area_entered(area: Area2D) -> void:
	_on_damage(null)

func _on_area_2d_collider_body_entered(body: Node2D) -> void:
	_on_damage(null)
