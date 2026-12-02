# scripts/autoloads/audio_manager.gd
# Efeitos sonoros com pool de players e trilha em loop.
# Limita repetições do mesmo som por frame para a horda não saturar o mix.
extends Node

const SFX_DIR: String = "res://assets/audio/game2d/"
const POOL_SIZE: int = 18
const MIN_REPEAT_GAP: float = 0.045  # segundos mínimos entre dois disparos do mesmo som

var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _cache: Dictionary = {}
var _last_played: Dictionary = {}
var _music: AudioStreamPlayer = null
var _music_name: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_music.finished.connect(_on_music_finished)


func _get_stream(sfx_name: String) -> AudioStream:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var path: String = SFX_DIR + sfx_name + ".wav"
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
	else:
		push_warning("[AudioManager] Som ausente: %s" % path)
	_cache[sfx_name] = stream
	return stream


func _linear_to_db_safe(v: float) -> float:
	if v <= 0.001:
		return -80.0
	return linear_to_db(v)


func play(sfx_name: String, volume: float = 1.0, pitch_variation: float = 0.06) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sfx_name, -1.0)) < MIN_REPEAT_GAP:
		return
	_last_played[sfx_name] = now
	var stream: AudioStream = _get_stream(sfx_name)
	if stream == null:
		return
	var p: AudioStreamPlayer = _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = _linear_to_db_safe(volume * float(SaveManager.get_setting("sfx")))
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


func play_music(music_name: String) -> void:
	if _music_name == music_name and _music.playing:
		return
	_music_name = music_name
	_music.stream = _get_stream(music_name)
	refresh_music_volume()
	if _music.stream != null:
		_music.play()


func stop_music() -> void:
	_music_name = ""
	_music.stop()


func refresh_music_volume() -> void:
	_music.volume_db = _linear_to_db_safe(float(SaveManager.get_setting("music")) * 0.8)


func _on_music_finished() -> void:
	if _music_name != "":
		_music.play()
