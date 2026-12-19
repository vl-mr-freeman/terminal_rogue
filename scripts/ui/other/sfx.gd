extends Node
## Центральная звуковая система проекта (autoload Sfx).
##
## Три канала звука:
##   1. UI — полифонический AudioStreamPlayer (не позиционный): клики кнопок
##      и прочие звуки интерфейса (см. UISfx).
##   2. Мир — play_at(): одноразовый позиционный AudioStreamPlayer2D прямо
##      в текущей сцене. Выстрелы, лечение, способность, урон — эффекты
##      звучат ИЗ ТОЧКИ события, никаких AudioStreamPlayer2D внутри актёров.
##   3. Музыка — play_music()/stop_music(): один непозиционный плеер на весь
##      проект (фоновая «космическая» подложка уровня ведёт себя через
##      EnvironmentMusic в сцене уровня, но сам плеер живёт здесь и не
##      зависит от пересоздания сцен).

const DEFAULT_PRESS := preload("res://assets/audio/ui/button_pressed.sfxr")
const DEFAULT_RELEASE := preload("res://assets/audio/ui/button_released.sfxr")

var _player: AudioStreamPlayer
var _music: AudioStreamPlayer

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.stream = AudioStreamPolyphonic.new()
	_player.bus = &"Master"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	_player.play()


# ════════════ UI (полифонический, не позиционный) ════════════

func play_press() -> void:
	_play(DEFAULT_PRESS, Vector2(0.95, 1.05))

func play_release() -> void:
	_play(DEFAULT_RELEASE, Vector2(0.85, 0.95))

func play_stream(stream: AudioStream, pitch_range := Vector2(0.95, 1.05)) -> void:
	_play(stream, pitch_range)

func _play(stream: AudioStream, pitch_range: Vector2) -> void:
	var playback := _player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null:
		return
	playback.play_stream(stream, 0.0, 0.0, randf_range(pitch_range.x, pitch_range.y))


# ════════════ Мир (позиционный одноразовый SFX) ════════════

## Проиграть звук в мировой точке: создаёт временный AudioStreamPlayer2D
## в текущей сцене, освобождает его по окончании. Потоки Актёров больше не
## нуждаются в собственных AudioStreamPlayer2D.
func play_at(stream: AudioStream, at_global_position: Vector2,
		pitch_range := Vector2(0.95, 1.05), volume_db := 0.0) -> void:
	if stream == null:
		return
	var world := get_tree().current_scene
	if world == null:
		return
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = &"Master"
	player.volume_db = volume_db
	player.pitch_scale = randf_range(pitch_range.x, pitch_range.y)
	world.add_child(player)
	player.global_position = at_global_position
	player.finished.connect(player.queue_free)
	player.play()


# ════════════ Музыка (фоновая подложка) ════════════

## Запустить (или плавно подменить) фоновую музыку.
func play_music(stream: AudioStream, volume_db := 0.0) -> void:
	if stream == null:
		return
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.bus = &"Master"
		# Музыка живёт при любой паузе/time_scale (menu_main и т.п.).
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_music)
	if _music.stream == stream and _music.playing:
		return
	_music.stream = stream
	_music.volume_db = volume_db
	_music.play()

func stop_music() -> void:
	if _music:
		_music.stop()

func set_music_pitch(value: float) -> void:
	if _music:
		_music.pitch_scale = value

func get_music_pitch() -> float:
	return _music.pitch_scale if _music else 1.0
