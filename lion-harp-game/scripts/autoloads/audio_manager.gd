# scripts/autoloads/audio_manager.gd
# Efeitos sonoros com pool de players e trilha em loop.
# Limita repetições do mesmo som por frame para a horda não saturar o mix.
extends Node

const SFX_DIR: String = "res://assets/audio/game2d/"
const POOL_SIZE: int = 14
const MIN_REPEAT_GAP: float = 0.045  # segundos mínimos entre dois disparos do mesmo som
const MUSIC_CROSSFADE_DEFAULT: float = 0.6
const MUSIC_MUFFLE_MULT: float = 0.42
const BOSS_PITCH: float = 1.06

# Sons longos/importantes que nunca podem ser cortados pelo round-robin da horda.
const PRIORITY_SFX: Array[String] = [
	"boss_roar", "level_up", "explosion", "victory", "defeat", "purchase", "ui_confirm", "chest",
]

var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _priority_pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_played: Dictionary = {}

var _music_a: AudioStreamPlayer = null
var _music_b: AudioStreamPlayer = null
var _music_active: AudioStreamPlayer = null
var _music_name: String = ""
var _boss_tension: bool = false
var _muffled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for i in range(PRIORITY_SFX.size()):
		var pp := AudioStreamPlayer.new()
		add_child(pp)
		_priority_pool.append(pp)
	_music_a = AudioStreamPlayer.new()
	add_child(_music_a)
	_music_a.finished.connect(_on_music_finished.bind(_music_a))
	_music_b = AudioStreamPlayer.new()
	add_child(_music_b)
	_music_b.finished.connect(_on_music_finished.bind(_music_b))
	_music_active = _music_a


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
	var p: AudioStreamPlayer
	var idx: int = PRIORITY_SFX.find(sfx_name)
	if idx >= 0:
		p = _priority_pool[idx]
	else:
		p = _pool[_next]
		_next = (_next + 1) % POOL_SIZE
	p.stream = stream
	p.volume_db = _linear_to_db_safe(volume * float(SaveManager.get_setting("sfx")))
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


# ─── Música ──────────────────────────────────────────────────────────────────
func play_music(music_name: String, fade_sec: float = MUSIC_CROSSFADE_DEFAULT) -> void:
	if _music_name == music_name and _music_active.playing:
		return
	var stream: AudioStream = _get_stream(music_name)
	if stream == null:
		return
	_music_name = music_name
	var incoming: AudioStreamPlayer = _music_b if _music_active == _music_a else _music_a
	var outgoing: AudioStreamPlayer = _music_active
	incoming.stream = stream
	incoming.pitch_scale = BOSS_PITCH if _boss_tension else 1.0
	incoming.volume_db = -80.0
	incoming.play()
	_music_active = incoming
	var target_db: float = _music_target_db()
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db", target_db, maxf(0.01, fade_sec))
	if outgoing != null and outgoing != incoming and outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -80.0, maxf(0.01, fade_sec))
		tw.chain().tween_callback(outgoing.stop)


func stop_music() -> void:
	_music_name = ""
	_music_a.stop()
	_music_b.stop()


func _music_target_db() -> float:
	var base: float = _linear_to_db_safe(float(SaveManager.get_setting("music")) * 0.8)
	if _boss_tension:
		base += 2.0
	if _muffled:
		base -= _linear_to_db_safe(1.0) - _linear_to_db_safe(MUSIC_MUFFLE_MULT)
	return base


func set_music_muffled(muffled: bool) -> void:
	_muffled = muffled
	refresh_music_volume()


func set_boss_music(active: bool) -> void:
	var boss_path: String = SFX_DIR + "music_boss.wav"
	if ResourceLoader.exists(boss_path):
		if active:
			play_music("music_boss")
		elif _music_name == "music_boss":
			play_music("music_dungeon")
		return
	# Sem faixa dedicada: só intensifica a música atual (pitch + leve ganho).
	_boss_tension = active
	if _music_active != null:
		_music_active.pitch_scale = BOSS_PITCH if active else 1.0
	refresh_music_volume()


func refresh_music_volume() -> void:
	if _music_active == null:
		return
	var tw: Tween = create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_music_active, "volume_db", _music_target_db(), 0.15)


func _on_music_finished(player: AudioStreamPlayer) -> void:
	if _music_name != "" and player == _music_active:
		player.play()


func _exit_tree() -> void:
	_cache.clear()
