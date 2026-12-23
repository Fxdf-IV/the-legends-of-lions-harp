# scripts/autoloads/audio_manager.gd
# Efeitos sonoros com pool de players e trilha em loop.
# Limita repetições do mesmo som por frame para a horda não saturar o mix.
extends Node

const SFX_DIR: String = "res://assets/audio/game2d/"
const POOL_SIZE: int = 14
const SPATIAL_POOL_SIZE: int = 8
const MIN_REPEAT_GAP: float = 0.045  # segundos mínimos entre dois disparos do mesmo som
const MUSIC_CROSSFADE_DEFAULT: float = 0.6
const MUSIC_MUFFLE_MULT: float = 0.42
const BOSS_PITCH: float = 1.06

# Sons longos/importantes que nunca podem ser cortados pelo round-robin da horda.
const PRIORITY_SFX: Array[String] = [
	"boss_roar", "level_up", "explosion", "victory", "defeat", "purchase", "ui_confirm", "chest", "portal_open", "ground_slam", "ultimate",
]
const UI_SFX: Array[String] = ["ui_click", "ui_confirm", "purchase", "level_up"]
const MUSIC_PLAYLISTS: Dictionary = {
	"music_menu": ["music_menu", "music_menu_2"],
	"music_tavern": ["music_tavern", "music_tavern_2"],
	"music_dungeon": ["music_dungeon", "music_dungeon_2"],
	"music_miniboss": ["music_miniboss"],
	"music_boss": ["music_boss"],
	"music_final_boss": ["music_boss"],
}

var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var _pool_2d: Array[AudioStreamPlayer2D] = []
var _next_2d: int = 0
var _priority_pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last_played: Dictionary = {}
var _variant_idx: Dictionary = {}

var _music_a: AudioStreamPlayer = null
var _music_b: AudioStreamPlayer = null
var _music_active: AudioStreamPlayer = null
var _music_cue: String = ""
var _music_name: String = ""
var _playlist_cursor: Dictionary = {}
var _music_in_tw: Tween = null
var _music_out_tw: Tween = null
var _boss_tension: bool = false
var _boss_enraged: bool = false
var _muffled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var has_music_bus: bool = AudioServer.get_bus_index("Music") >= 0
	var has_sfx_bus: bool = AudioServer.get_bus_index("SFX") >= 0
	var has_ui_bus: bool = AudioServer.get_bus_index("UI") >= 0
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		if has_sfx_bus:
			p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	for i in range(SPATIAL_POOL_SIZE):
		var p2 := AudioStreamPlayer2D.new()
		p2.max_distance = 980.0
		p2.attenuation = 1.6
		if has_sfx_bus:
			p2.bus = &"SFX"
		add_child(p2)
		_pool_2d.append(p2)
	for i in range(PRIORITY_SFX.size()):
		var pp := AudioStreamPlayer.new()
		if PRIORITY_SFX[i] in UI_SFX and has_ui_bus:
			pp.bus = &"UI"
		elif has_sfx_bus:
			pp.bus = &"SFX"
		add_child(pp)
		_priority_pool.append(pp)
	_music_a = AudioStreamPlayer.new()
	if has_music_bus:
		_music_a.bus = &"Music"
	add_child(_music_a)
	_music_a.finished.connect(_on_music_finished.bind(_music_a))
	_music_b = AudioStreamPlayer.new()
	if has_music_bus:
		_music_b.bus = &"Music"
	add_child(_music_b)
	_music_b.finished.connect(_on_music_finished.bind(_music_b))
	_music_active = _music_a


func _get_stream(sfx_name: String) -> AudioStream:
	if _cache.has(sfx_name):
		return _cache[sfx_name]
	var ogg_path: String = SFX_DIR + sfx_name + ".ogg"
	var wav_path: String = SFX_DIR + sfx_name + ".wav"
	var stream: AudioStream = null
	if ResourceLoader.exists(ogg_path):
		stream = load(ogg_path)
	elif ResourceLoader.exists(wav_path):
		stream = load(wav_path)
	else:
		push_warning("[AudioManager] Som ausente: %s" % wav_path)
	if stream is AudioStreamOggVorbis and sfx_name.begins_with("music_"):
		(stream as AudioStreamOggVorbis).loop = sfx_name in ["music_miniboss", "music_boss"]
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
		var target_bus: String = "UI" if sfx_name in UI_SFX else "SFX"
		if AudioServer.get_bus_index(target_bus) >= 0:
			p.bus = StringName(target_bus)
	p.stream = stream
	p.volume_db = _linear_to_db_safe(volume * float(SaveManager.get_setting("sfx")))
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


func play_at(sfx_name: String, world_pos: Vector2, volume: float = 1.0, pitch_variation: float = 0.06) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(sfx_name, -1.0)) < MIN_REPEAT_GAP:
		return
	_last_played[sfx_name] = now
	var stream: AudioStream = _get_stream(sfx_name)
	if stream == null or _pool_2d.is_empty():
		return
	var p: AudioStreamPlayer2D = _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	p.global_position = world_pos
	p.stream = stream
	p.volume_db = _linear_to_db_safe(volume * float(SaveManager.get_setting("sfx")))
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.play()


func play_variant(base_name: String, count: int, volume: float = 1.0, pitch_variation: float = 0.06, world_pos: Variant = null) -> void:
	var var_key: String = "var:" + base_name
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(var_key, -1.0)) < MIN_REPEAT_GAP:
		return
	_last_played[var_key] = now
	if count <= 1:
		if world_pos is Vector2:
			play_at("%s_1" % base_name, world_pos as Vector2, volume, pitch_variation)
		else:
			play("%s_1" % base_name, volume, pitch_variation)
		return
	var prev: int = int(_variant_idx.get(base_name, 0))
	var pick: int = randi_range(1, count)
	if pick == prev:
		pick = (pick % count) + 1
	_variant_idx[base_name] = pick
	var sfx_name: String = "%s_%d" % [base_name, pick]
	if world_pos is Vector2:
		play_at(sfx_name, world_pos as Vector2, volume, pitch_variation)
	else:
		play(sfx_name, volume, pitch_variation)
func _target_music_pitch() -> float:
	if _boss_enraged:
		return 1.12
	return BOSS_PITCH if _boss_tension else 1.0


func play_music(music_name: String, fade_sec: float = MUSIC_CROSSFADE_DEFAULT) -> void:
	if _music_cue == music_name and _music_active != null and _music_active.playing:
		return
	var tracks: Array = MUSIC_PLAYLISTS.get(music_name, [music_name])
	if tracks.is_empty():
		return
	var idx: int = int(_playlist_cursor.get(music_name, 0)) % tracks.size()
	_playlist_cursor[music_name] = (idx + 1) % tracks.size()
	var track_id: String = String(tracks[idx])
	var stream: AudioStream = _get_stream(track_id)
	if stream == null and idx != 0:
		track_id = String(tracks[0])
		stream = _get_stream(track_id)
	if stream == null:
		return
	_boss_enraged = false
	_start_music_stream(music_name, track_id, stream, fade_sec)


func _start_music_stream(cue_name: String, track_id: String, stream: AudioStream, fade_sec: float) -> void:
	if _music_in_tw != null and is_instance_valid(_music_in_tw):
		_music_in_tw.kill()
	_music_in_tw = null
	if _music_out_tw != null and is_instance_valid(_music_out_tw):
		_music_out_tw.kill()
	_music_out_tw = null
	var incoming: AudioStreamPlayer = _music_b if _music_active == _music_a else _music_a
	var outgoing: AudioStreamPlayer = _music_active
	incoming.stop()
	incoming.stream = null
	_music_cue = cue_name
	_music_name = track_id
	_music_active = incoming
	incoming.stream = stream
	incoming.pitch_scale = _target_music_pitch()
	var target_db: float = _music_target_db()
	if fade_sec <= 0.02:
		if outgoing != null and outgoing != incoming:
			outgoing.stop()
			outgoing.stream = null
			outgoing.volume_db = -80.0
		incoming.volume_db = target_db
		incoming.play()
		return
	incoming.volume_db = -80.0
	incoming.play()
	_music_in_tw = create_tween()
	_music_in_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_in_tw.set_ignore_time_scale(true)
	_music_in_tw.tween_property(incoming, "volume_db", target_db, fade_sec)
	if outgoing != null and outgoing != incoming and outgoing.playing:
		_music_out_tw = create_tween()
		_music_out_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_music_out_tw.set_ignore_time_scale(true)
		_music_out_tw.tween_property(outgoing, "volume_db", -80.0, fade_sec)
		_music_out_tw.tween_callback(func():
			if outgoing != _music_active:
				outgoing.stop()
				outgoing.stream = null
		)
	elif outgoing != null and outgoing != incoming:
		outgoing.stop()
		outgoing.stream = null


func stop_music() -> void:
	_music_cue = ""
	_music_name = ""
	if _music_in_tw != null and is_instance_valid(_music_in_tw):
		_music_in_tw.kill()
	_music_in_tw = null
	if _music_out_tw != null and is_instance_valid(_music_out_tw):
		_music_out_tw.kill()
	_music_out_tw = null
	if _music_a != null:
		_music_a.stop()
		_music_a.stream = null
	if _music_b != null:
		_music_b.stop()
		_music_b.stream = null


func _music_target_db() -> float:
	var base: float = _linear_to_db_safe(float(SaveManager.get_setting("music")) * 0.8)
	if _boss_tension:
		base += 2.0
	if _muffled:
		base -= _linear_to_db_safe(1.0) - _linear_to_db_safe(MUSIC_MUFFLE_MULT)
	return base


func set_music_muffled(muffled: bool) -> void:
	_muffled = muffled
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx >= 0 and AudioServer.get_bus_effect_count(music_idx) > 0:
		AudioServer.set_bus_effect_enabled(music_idx, 0, muffled)
	refresh_music_volume()


func set_boss_music(active: bool, kind: String = "final") -> void:
	if active:
		var cue: String = "music_miniboss" if kind == "mini" else "music_boss"
		if not ResourceLoader.exists(SFX_DIR + cue + ".ogg") and not ResourceLoader.exists(SFX_DIR + cue + ".wav"):
			cue = "music_boss"
		var has_track: bool = ResourceLoader.exists(SFX_DIR + cue + ".ogg") or ResourceLoader.exists(SFX_DIR + cue + ".wav")
		if has_track:
			_boss_tension = false
			play_music(cue)
			return
	else:
		if _music_cue in ["music_boss", "music_miniboss", "music_final_boss"]:
			_boss_tension = false
			play_music("music_dungeon")
			return
	# Sem faixa dedicada: só intensifica a música atual (pitch + leve ganho).
	_boss_tension = active
	if _music_active != null:
		_music_active.pitch_scale = _target_music_pitch()
	refresh_music_volume()


func set_boss_enraged(enabled: bool) -> void:
	_boss_enraged = enabled
	if _music_active != null:
		_music_active.pitch_scale = _target_music_pitch()


func refresh_music_volume() -> void:
	if _music_active == null or not is_inside_tree():
		return
	if _music_in_tw != null and is_instance_valid(_music_in_tw):
		_music_in_tw.kill()
	_music_in_tw = null
	var inactive: AudioStreamPlayer = _music_b if _music_active == _music_a else _music_a
	if inactive != null and inactive.playing and (_music_out_tw == null or not is_instance_valid(_music_out_tw) or not _music_out_tw.is_running()):
		inactive.stop()
		inactive.stream = null
	if not _music_active.playing:
		return
	var tw: Tween = create_tween()
	_music_in_tw = tw
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_property(_music_active, "volume_db", _music_target_db(), 0.15)


func _on_music_finished(player: AudioStreamPlayer) -> void:
	if _music_cue == "" or player != _music_active:
		return
	var tracks: Array = MUSIC_PLAYLISTS.get(_music_cue, [_music_cue])
	if tracks.size() <= 1:
		player.play()
		return
	var idx: int = int(_playlist_cursor.get(_music_cue, 0)) % tracks.size()
	_playlist_cursor[_music_cue] = (idx + 1) % tracks.size()
	var next_id: String = String(tracks[idx])
	var next_stream: AudioStream = _get_stream(next_id)
	if next_stream != null:
		_start_music_stream(_music_cue, next_id, next_stream, MUSIC_CROSSFADE_DEFAULT)
	else:
		player.play()


func stop_all() -> void:
	_music_cue = ""
	_music_name = ""
	if _music_in_tw != null and is_instance_valid(_music_in_tw):
		_music_in_tw.kill()
	_music_in_tw = null
	if _music_out_tw != null and is_instance_valid(_music_out_tw):
		_music_out_tw.kill()
	_music_out_tw = null
	if _music_a != null:
		_music_a.stop()
		_music_a.stream = null
	if _music_b != null:
		_music_b.stop()
		_music_b.stream = null
	for p in _pool:
		if p != null:
			p.stop()
			p.stream = null
	for pp in _priority_pool:
		if pp != null:
			pp.stop()
			pp.stream = null
	for p2 in _pool_2d:
		if p2 != null:
			p2.stop()
			p2.stream = null
	_cache.clear()
	_last_played.clear()


func _exit_tree() -> void:
	stop_all()
	for p in _pool:
		if is_instance_valid(p):
			p.queue_free()
	for pp in _priority_pool:
		if is_instance_valid(pp):
			pp.queue_free()
	for p2 in _pool_2d:
		if is_instance_valid(p2):
			p2.queue_free()
	if is_instance_valid(_music_a):
		_music_a.queue_free()
	if is_instance_valid(_music_b):
		_music_b.queue_free()
	_pool.clear()
	_pool_2d.clear()
	_priority_pool.clear()
	_music_a = null
	_music_b = null
	_music_active = null
