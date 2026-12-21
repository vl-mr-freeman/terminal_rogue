class_name PassiveDeathExplosion extends PassiveEffect

## Пассивка 04 «Взрыв врагов»: с шансом explosion_chance убитый враг взрывается,
## наносит enemy_damage врагам в радиусе explosion_radius и self_damage владельцу.
## После срабатывания взрыв уходит в cooldown и не может сработать снова,
## пока таймер не освободится (кулдаун считается только от реального взрыва).

@export_range(0.0, 1.0, 0.01) var explosion_chance := 0.25
@export_range(0.0, 500.0, 1.0) var explosion_radius := 80.0
@export_range(0.0, 500.0, 1.0) var enemy_damage := 60.0
@export_range(0.0, 500.0, 1.0) var self_damage := 10.0
@export_range(0.1, 60.0, 0.1) var cooldown := 8.0
@export var explosion_texture: Texture2D

var _timer := Timer.new()


func _bind() -> void:
	_timer.one_shot = true
	_timer.timeout.connect(readiness_changed.emit.bind(true))
	add_child(_timer)
	_health.killed.connect(_on_killed)


func _on_killed(target: ActorHealth, allow_chain: bool) -> void:
	if not _timer.is_stopped() or not allow_chain or not target.is_in_group("Enemy"):
		return
	if randf() >= explosion_chance:
		return
	_timer.start(cooldown)
	readiness_changed.emit(false)
	_detonate(target)


func _detonate(origin: ActorHealth) -> void:
	AbilityExplosion.detonate(_health, origin.global_position, explosion_radius,
		enemy_damage, self_damage, 0.65, explosion_texture, origin, 1.0)
