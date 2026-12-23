# scripts/animation/character_rig_2d.gd
# Rig unificado de animação 2D/2.5D: gerencia sombra, AnimatedSprite2D, âncoras por quadro,
# dinâmica de mola amortecida (squash/recoil/lean), shudder, smear no shader, ghosts e morte.
class_name CharacterRig2D
extends Node2D

signal step_triggered(step_index: int)

const DEFAULT_FALLBACK_H: float = 208.0

var profile: CharacterAnimProfile
var shadow: Sprite2D
var cast_shadow: Sprite2D
var body_pivot: Node2D
var sprite: AnimatedSprite2D
var entity_material: ShaderMaterial
var _cast_shadow_mat: ShaderMaterial = null

var facing_dir: String = "down"
var facing_left: bool = false

# Metadados por animação -> Arrays paralelos por frame:
#   _anim_offsets[anim][frame] = Vector2(ax, fh * 0.5 - ay) (ax ainda sem flip)
#   _anim_uv_bounds[anim][frame] = Vector2(u0, u1)
var _anchors_manifest: Dictionary = {}
var _anchors_base_dir: String = ""
var _anim_offsets: Dictionary = {}
var _anim_uv_bounds: Dictionary = {}
var _anim_tips: Dictionary = {}
var _anim_frame_sizes: Dictionary = {}
var _anim_atlas_sizes: Dictionary = {}
var _mat_cache: Dictionary = {}
var _last_cs_uv_bounds: Vector2 = Vector2(-1.0, -1.0)

# Molas amortecidas (semi-implícitas)
var _squash: Vector2 = Vector2.ONE
var _squash_vel: Vector2 = Vector2.ZERO
var _recoil: Vector2 = Vector2.ZERO
var _recoil_vel: Vector2 = Vector2.ZERO
var _lean_kick: float = 0.0
var _lean_vel: float = 0.0

# Timers de feedback
var _shudder_t: float = 0.0
var _shudder_dur: float = 0.1
var _shudder_amp: float = 0.0
var _shudder_dir: Vector2 = Vector2.RIGHT

var _smear_t: float = 0.0
var _smear_dur: float = 0.1
var _smear_world_dir: Vector2 = Vector2.RIGHT
var _smear_px: float = 0.0
var _smear_color: Color = Color.WHITE

var _white_flash: float = 0.0
var _white_flash_dur: float = 0.08
var _hit_flash: float = 0.0
var _hit_flash_dur: float = 0.12
var _hit_flash_color: Color = Color(1.0, 0.3, 0.28, 1.0)

# Controle de locomoção/estado
var _walk_t: float = 0.0
var _last_step: int = -1
var _was_moving: bool = false
var _prev_facing_key: String = ""
var _current_lift: float = 0.0
var _current_lean: float = 0.0
var _current_sway_px: float = 0.0
# Deslocamento da raiz e torção do tronco durante uma ação. Sem eles a animação de
# ataque vira "só os braços se mexem": o corpo nunca entra no golpe nem gira.
var _current_push: float = 0.0
var _current_twist: float = 0.0
var _death_tween: Tween = null


func setup(p_profile: CharacterAnimProfile) -> void:
	profile = p_profile if p_profile != null else CharacterAnimProfile.new()
	if shadow != null and is_instance_valid(shadow):
		shadow.queue_free()
	if cast_shadow != null and is_instance_valid(cast_shadow):
		cast_shadow.queue_free()
	if body_pivot != null and is_instance_valid(body_pivot):
		body_pivot.queue_free()

	_anim_frame_sizes.clear()
	_anim_atlas_sizes.clear()
	_mat_cache.clear()
	_last_cs_uv_bounds = Vector2(-1.0, -1.0)

	shadow = EnvUtil.make_shadow(profile.shadow_radius, profile.shadow_alpha)
	add_child(shadow)

	cast_shadow = Sprite2D.new()
	cast_shadow.z_index = -1
	cast_shadow.centered = true
	cast_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	const CAST_SHADOW_SHADER_PATH := "res://assets/shaders/hd2d_cast_shadow.gdshader"
	if ResourceLoader.exists(CAST_SHADOW_SHADER_PATH):
		var cs_shader: Shader = load(CAST_SHADOW_SHADER_PATH)
		if cs_shader != null:
			_cast_shadow_mat = ShaderMaterial.new()
			_cast_shadow_mat.shader = cs_shader
			_cast_shadow_mat.set_shader_parameter("shadow_color", Color(0.03, 0.02, 0.06, 0.42))
			_cast_shadow_mat.set_shader_parameter("blur_px", 2.2)
			_cast_shadow_mat.set_shader_parameter("frame_uv_bounds", Vector2(0.0, 1.0))
			_last_cs_uv_bounds = Vector2(0.0, 1.0)
			cast_shadow.material = _cast_shadow_mat
			cast_shadow.modulate = Color.WHITE
		else:
			_cast_shadow_mat = null
			cast_shadow.material = EnvUtil.unshaded_material()
			cast_shadow.modulate = Color(0.03, 0.02, 0.06, 0.42)
	else:
		_cast_shadow_mat = null
		cast_shadow.material = EnvUtil.unshaded_material()
		cast_shadow.modulate = Color(0.03, 0.02, 0.06, 0.42)
	cast_shadow.position = Vector2(-11.0, 4.0)
	cast_shadow.scale = Vector2(profile.sprite_scale * 1.04, profile.sprite_scale * 0.46)
	cast_shadow.skew = -0.58
	add_child(cast_shadow)

	body_pivot = Node2D.new()
	add_child(body_pivot)

	sprite = AnimatedSprite2D.new()
	sprite.scale = Vector2(profile.sprite_scale, profile.sprite_scale)
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sprite.sprite_frames = sf
	entity_material = EnvUtil.make_entity_material()
	sprite.material = entity_material
	body_pivot.add_child(sprite)
	# Animações que rodam sozinhas (NPCs) trocam de quadro fora do set_locomotion: sem
	# ressincronizar, o shader recorta pela janela UV do quadro antigo e o sprite pisca.
	sprite.frame_changed.connect(sync_frame_anchor)

	_walk_t = randf() * TAU
	if profile.anchors_path != "":
		load_anchors(profile.anchors_path)


func _exit_tree() -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
		_death_tween = null


func has_anchors() -> bool:
	return not _anchors_manifest.is_empty()


func load_anchors(json_path: String) -> void:
	if json_path == "" or not FileAccess.file_exists(json_path):
		return
	var f: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_anchors_manifest = parsed
		_anchors_base_dir = json_path.get_base_dir()
		if not _anchors_base_dir.ends_with("/"):
			_anchors_base_dir += "/"


func _lookup_manifest_entry(tex_path: String) -> Dictionary:
	if _anchors_manifest.is_empty() or tex_path == "":
		return {}
	if _anchors_base_dir != "" and tex_path.begins_with(_anchors_base_dir):
		var rel: String = tex_path.substr(_anchors_base_dir.length())
		if _anchors_manifest.has(rel):
			return _anchors_manifest[rel]
	var fn: String = tex_path.get_file()
	if _anchors_manifest.has(fn):
		return _anchors_manifest[fn]
	return {}


func _register_sheet_frames(anim_name: String, tex: Texture2D, tex_path: String, cols: int) -> void:
	var sf: SpriteFrames = sprite.sprite_frames
	var entry: Dictionary = _lookup_manifest_entry(tex_path)
	var eff_cols: int = int(entry.get("cols", cols)) if not entry.is_empty() else cols
	eff_cols = maxi(eff_cols, 1)

	var tex_w: int = tex.get_width()
	var tex_h: int = tex.get_height()
	var fw: int = int(tex_w / eff_cols)
	var fh: int = tex_h
	var frames_meta: Array = entry.get("frames", [])

	var offsets: Array[Vector2] = []
	var bounds: Array[Vector2] = []
	var tips: Array[Vector2] = []
	for i in range(eff_cols):
		var frame_tex: Texture2D
		if eff_cols == 1:
			frame_tex = tex
			bounds.append(Vector2(0.0, 1.0))
		else:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * fw, 0, fw, fh)
			frame_tex = at
			var u0: float = float(i * fw) / float(maxi(tex_w, 1))
			var u1: float = float((i + 1) * fw) / float(maxi(tex_w, 1))
			bounds.append(Vector2(u0, u1))
		sf.add_frame(anim_name, frame_tex)
		if i < frames_meta.size() and typeof(frames_meta[i]) == TYPE_DICTIONARY:
			var fm: Dictionary = frames_meta[i]
			var ax: float = float(fm.get("ax", 0.0))
			var ay: float = float(fm.get("ay", fh))
			offsets.append(Vector2(ax, float(fh) * 0.5 - ay))
			var tip_raw: Variant = fm.get("tip", null)
			if typeof(tip_raw) == TYPE_ARRAY and (tip_raw as Array).size() >= 2:
				tips.append(Vector2(float(tip_raw[0]), float(tip_raw[1])))
			else:
				tips.append(Vector2.ZERO)
		else:
			offsets.append(Vector2(0.0, -float(fh) * 0.5))
			tips.append(Vector2.ZERO)

	_anim_offsets[anim_name] = offsets
	_anim_uv_bounds[anim_name] = bounds
	_anim_tips[anim_name] = tips
	_anim_frame_sizes[anim_name] = Vector2(float(fw), float(fh))
	_anim_atlas_sizes[anim_name] = Vector2(float(tex_w), float(tex_h))


func _copy_anim_frames(dst_anim: String, src_anim: String, reverse: bool = false) -> void:
	var sf: SpriteFrames = sprite.sprite_frames
	if not sf.has_animation(src_anim):
		return
	var cnt: int = sf.get_frame_count(src_anim)
	var src_off: Array = _anim_offsets.get(src_anim, [])
	var src_uv: Array = _anim_uv_bounds.get(src_anim, [])
	var src_tip: Array = _anim_tips.get(src_anim, [])
	var offsets: Array[Vector2] = []
	var bounds: Array[Vector2] = []
	var tips: Array[Vector2] = []
	var indices: Array[int] = []
	if reverse:
		for i in range(cnt - 1, -1, -1):
			indices.append(i)
	else:
		for i in range(cnt):
			indices.append(i)
	for idx in indices:
		sf.add_frame(dst_anim, sf.get_frame_texture(src_anim, idx))
		offsets.append(src_off[idx] if idx < src_off.size() else Vector2(0.0, -DEFAULT_FALLBACK_H * 0.5))
		bounds.append(src_uv[idx] if idx < src_uv.size() else Vector2(0.0, 1.0))
		tips.append(src_tip[idx] if idx < src_tip.size() else Vector2.ZERO)
	_anim_offsets[dst_anim] = offsets
	_anim_uv_bounds[dst_anim] = bounds
	_anim_tips[dst_anim] = tips
	if _anim_frame_sizes.has(src_anim):
		_anim_frame_sizes[dst_anim] = _anim_frame_sizes[src_anim]
	if _anim_atlas_sizes.has(src_anim):
		_anim_atlas_sizes[dst_anim] = _anim_atlas_sizes[src_anim]


func add_sheet_set(prefix: String, dir_path: String, walk_fps: float, atk_fps: float, fallback_tex: Texture2D, idle_down_override: Texture2D = null, cols: int = -1) -> void:
	var sf: SpriteFrames = sprite.sprite_frames
	var n_cols: int = cols if cols > 0 else profile.default_cols
	for dir in ["down", "up", "side"]:
		var walk_path: String = dir_path + "walk_%s.png" % dir
		var atk_path: String = dir_path + "attack_%s.png" % dir
		var walk_tex: Texture2D = load(walk_path)
		var atk_tex: Texture2D = load(atk_path)
		var walk_name: String = prefix + "walk_" + dir
		var idle_name: String = prefix + "idle_" + dir
		var atk_name: String = prefix + "attack_" + dir
		var back_name: String = prefix + "walkback_" + dir

		sf.add_animation(walk_name)
		sf.set_animation_speed(walk_name, walk_fps)
		sf.set_animation_loop(walk_name, true)

		sf.add_animation(idle_name)
		sf.set_animation_speed(idle_name, 4.5 if prefix == "raged_" else 4.0)
		sf.set_animation_loop(idle_name, true)

		sf.add_animation(atk_name)
		sf.set_animation_speed(atk_name, atk_fps)
		sf.set_animation_loop(atk_name, false)

		if walk_tex != null:
			_register_sheet_frames(walk_name, walk_tex, walk_path, n_cols)
			var w_off: Array = _anim_offsets.get(walk_name, [])
			var w_uv: Array = _anim_uv_bounds.get(walk_name, [])
			if dir == "down" and idle_down_override != null:
				var ov_path: String = idle_down_override.resource_path
				_register_sheet_frames(idle_name, idle_down_override, ov_path, 1)
			else:
				sf.add_frame(idle_name, sf.get_frame_texture(walk_name, 0))
				var ioff: Array[Vector2] = [w_off[0] if w_off.size() > 0 else Vector2(0.0, -DEFAULT_FALLBACK_H * 0.5)]
				var iuv: Array[Vector2] = [w_uv[0] if w_uv.size() > 0 else Vector2(0.0, 1.0)]
				_anim_offsets[idle_name] = ioff
				_anim_uv_bounds[idle_name] = iuv
				if _anim_frame_sizes.has(walk_name):
					_anim_frame_sizes[idle_name] = _anim_frame_sizes[walk_name]
				if _anim_atlas_sizes.has(walk_name):
					_anim_atlas_sizes[idle_name] = _anim_atlas_sizes[walk_name]
		elif fallback_tex != null:
			_register_sheet_frames(walk_name, fallback_tex, fallback_tex.resource_path, 1)
			var itex: Texture2D = idle_down_override if (dir == "down" and idle_down_override != null) else fallback_tex
			_register_sheet_frames(idle_name, itex, itex.resource_path, 1)

		sf.add_animation(back_name)
		sf.set_animation_speed(back_name, walk_fps * 0.82)
		sf.set_animation_loop(back_name, true)
		_copy_anim_frames(back_name, walk_name, true)

		# Corrida: folha própria run_<dir>.png; sem ela, a caminhada acelerada
		var run_path: String = dir_path + "run_%s.png" % dir
		var has_run: bool = ResourceLoader.exists(run_path)
		add_single_anim(prefix + "run_" + dir, run_path if has_run else "", RUN_FPS if has_run else walk_fps * 1.35, true, walk_name, 6)

		if atk_tex != null:
			_register_sheet_frames(atk_name, atk_tex, atk_path, n_cols)
		elif sf.get_frame_count(walk_name) > 0:
			sf.add_frame(atk_name, sf.get_frame_texture(walk_name, 0))
			var w_off2: Array = _anim_offsets.get(walk_name, [])
			var w_uv2: Array = _anim_uv_bounds.get(walk_name, [])
			var aoff: Array[Vector2] = [w_off2[0] if w_off2.size() > 0 else Vector2(0.0, -DEFAULT_FALLBACK_H * 0.5)]
			var auv: Array[Vector2] = [w_uv2[0] if w_uv2.size() > 0 else Vector2(0.0, 1.0)]
			_anim_offsets[atk_name] = aoff
			_anim_uv_bounds[atk_name] = auv
			if _anim_frame_sizes.has(walk_name):
				_anim_frame_sizes[atk_name] = _anim_frame_sizes[walk_name]
			if _anim_atlas_sizes.has(walk_name):
				_anim_atlas_sizes[atk_name] = _anim_atlas_sizes[walk_name]
		elif fallback_tex != null:
			_register_sheet_frames(atk_name, fallback_tex, fallback_tex.resource_path, 1)


func add_single_anim(anim_name: String, tex_path: String, fps: float, loop: bool, fallback_anim: String = "", cols: int = -1, fallback_tex: Texture2D = null) -> void:
	var sf: SpriteFrames = sprite.sprite_frames
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	var tex: Texture2D = load(tex_path) if tex_path != "" else null
	if tex != null:
		var n_cols: int = cols if cols > 0 else profile.default_cols
		_register_sheet_frames(anim_name, tex, tex_path, n_cols)
	elif fallback_anim != "" and sf.has_animation(fallback_anim) and sf.get_frame_count(fallback_anim) > 0:
		_copy_anim_frames(anim_name, fallback_anim, false)
	elif fallback_tex != null:
		_register_sheet_frames(anim_name, fallback_tex, fallback_tex.resource_path, 1)


func add_static_sprite(anim_name: String, tex: Texture2D) -> void:
	if tex == null:
		return
	var sf: SpriteFrames = sprite.sprite_frames
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	else:
		sf.clear(anim_name)
	sf.set_animation_speed(anim_name, 1.0)
	sf.set_animation_loop(anim_name, true)
	_register_sheet_frames(anim_name, tex, tex.resource_path, 1)


func sync_frame_anchor() -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var anim: StringName = sprite.animation
	var sf: SpriteFrames = sprite.sprite_frames
	if not sf.has_animation(anim) or sf.get_frame_count(anim) <= 0:
		sprite.offset = Vector2(0.0, -DEFAULT_FALLBACK_H * 0.5)
		if cast_shadow != null and is_instance_valid(cast_shadow):
			cast_shadow.texture = null
		if entity_material != null:
			entity_material.set_shader_parameter("frame_uv_bounds", Vector2(0.0, 1.0))
		if _cast_shadow_mat != null and _last_cs_uv_bounds != Vector2(0.0, 1.0):
			_last_cs_uv_bounds = Vector2(0.0, 1.0)
			_cast_shadow_mat.set_shader_parameter("frame_uv_bounds", Vector2(0.0, 1.0))
		return

	var idx: int = clampi(sprite.frame, 0, sf.get_frame_count(anim) - 1)
	var key: String = String(anim)
	if _anim_offsets.has(key):
		var offs: Array = _anim_offsets[key]
		if idx < offs.size():
			var anc: Vector2 = offs[idx]
			sprite.offset = Vector2(anc.x if sprite.flip_h else -anc.x, anc.y)
		else:
			var t0: Texture2D = sf.get_frame_texture(anim, idx)
			sprite.offset = Vector2(0.0, -float(t0.get_height()) * 0.5 if t0 != null else -DEFAULT_FALLBACK_H * 0.5)
	else:
		var cur_tex: Texture2D = sf.get_frame_texture(anim, idx)
		sprite.offset = Vector2(0.0, -float(cur_tex.get_height()) * 0.5 if cur_tex != null else -DEFAULT_FALLBACK_H * 0.5)

	if cast_shadow != null and is_instance_valid(cast_shadow):
		cast_shadow.texture = sf.get_frame_texture(anim, idx)
		cast_shadow.flip_h = sprite.flip_h
		cast_shadow.offset = sprite.offset

	var uv_b := Vector2(0.0, 1.0)
	if _anim_uv_bounds.has(key):
		var uvs: Array = _anim_uv_bounds[key]
		if idx < uvs.size():
			uv_b = uvs[idx]
	if entity_material != null:
		entity_material.set_shader_parameter("frame_uv_bounds", uv_b)
	if _cast_shadow_mat != null and _last_cs_uv_bounds != uv_b:
		_last_cs_uv_bounds = uv_b
		_cast_shadow_mat.set_shader_parameter("frame_uv_bounds", uv_b)


func get_weapon_tip_local(anim_name: String = "", frame_idx: int = -1, fallback: Vector2 = Vector2(40.0, -44.0)) -> Vector2:
	var key: String = anim_name if anim_name != "" else (String(sprite.animation) if sprite != null else "")
	var idx: int = frame_idx if frame_idx >= 0 else (sprite.frame if sprite != null else 0)
	var base_pos: Vector2 = body_pivot.position if body_pivot != null else Vector2.ZERO
	var flipped: bool = sprite.flip_h if sprite != null else facing_left
	if _anim_tips.has(key):
		var tips: Array = _anim_tips[key]
		if idx >= 0 and idx < tips.size() and tips[idx] != Vector2.ZERO:
			var t: Vector2 = tips[idx] * profile.sprite_scale
			if flipped:
				t.x = -t.x
			return base_pos + t
	var fb := fallback
	if flipped:
		fb.x = -fb.x
	return base_pos + fb


func update_direction(vec: Vector2, allow_mirror_vertical: bool = false, force_instant: bool = false) -> void:
	if vec.length_squared() < 0.01:
		return
	if profile.direction_mode == "1dir_flip":
		if absf(vec.x) > 2.0 or force_instant:
			facing_left = vec.x < 0.0
		return

	var ax: float = absf(vec.x)
	var ay: float = absf(vec.y)
	var hyst: float = 0.0 if force_instant else profile.turn_hysteresis
	var use_vertical: bool
	if facing_dir == "side":
		use_vertical = ay > ax * (0.85 + hyst)
	else:
		use_vertical = ay * (1.0 + hyst) > ax * 0.85

	if use_vertical:
		facing_dir = "up" if vec.y < 0.0 else "down"
		facing_left = (vec.x < -0.15) if allow_mirror_vertical else false
	else:
		facing_dir = "side"
		facing_left = vec.x < 0.0


func check_turn_pop(is_action_active: bool) -> void:
	var facing_key: String = facing_dir + ("L" if facing_left else "R")
	if facing_key != _prev_facing_key:
		if _prev_facing_key != "" and not is_action_active:
			impulse_squash(Vector2(0.94, 1.05))
		_prev_facing_key = facing_key


func check_locomotion_transition(is_moving: bool, is_action_active: bool) -> void:
	if not is_action_active:
		if is_moving and not _was_moving:
			impulse_squash(Vector2(0.94, 1.06))
		elif not is_moving and _was_moving:
			impulse_squash(Vector2(1.07, 0.93))
	_was_moving = is_moving


func impulse_squash(target: Vector2, kick_vel: Vector2 = Vector2.ZERO) -> void:
	_squash = target
	_squash_vel += kick_vel


func impulse_recoil(offset: Vector2) -> void:
	_recoil = offset
	_recoil_vel += offset * 2.0


func impulse_lean(amount: float) -> void:
	_lean_kick = amount


func trigger_shudder(strength: float, duration: float = 0.11, dir: Vector2 = Vector2.RIGHT) -> void:
	_shudder_amp = maxf(_shudder_amp, strength)
	_shudder_dur = maxf(duration, 0.02)
	_shudder_t = _shudder_dur
	_shudder_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT


func trigger_smear(world_dir: Vector2, strength_px: float, duration: float = 0.09, color: Color = Color.WHITE) -> void:
	if strength_px <= 0.1 or duration <= 0.005:
		return
	_smear_world_dir = world_dir.normalized() if world_dir.length_squared() > 0.001 else Vector2.RIGHT
	_smear_px = strength_px
	_smear_dur = duration
	_smear_t = duration
	_smear_color = color


func trigger_white_flash(duration: float = 0.08) -> void:
	_white_flash_dur = maxf(duration, 0.01)
	_white_flash = _white_flash_dur


func trigger_hit_flash(color: Color, duration: float = 0.12) -> void:
	_hit_flash_color = color
	_hit_flash_dur = maxf(duration, 0.01)
	_hit_flash = _hit_flash_dur


const RUN_FPS: float = 14.0


func set_locomotion(anim_name: String, speed_scale: float, is_moving: bool, is_backpedaling: bool, velocity: Vector2, move_speed_ref: float, boost_mult: float = 1.0, flip_override: int = -1) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	sprite.flip_h = facing_left if flip_override < 0 else (flip_override == 1)
	if sprite.sprite_frames.has_animation(anim_name) and sprite.animation != anim_name:
		sprite.play(anim_name)
	sprite.speed_scale = speed_scale if is_moving else 1.0
	sync_frame_anchor()

	if is_moving:
		var n_frames: int = maxi(sprite.sprite_frames.get_frame_count(sprite.animation), 1)
		if n_frames > 1:
			var cyc: float = fposmod((float(sprite.frame) + sprite.frame_progress) / float(n_frames), 1.0)
			# Folhas de corrida já trazem salto e inclinação desenhados
			var drawn: float = 0.3 if anim_name.contains("run_") and n_frames >= 6 else 1.0
			boost_mult *= drawn
			var amp: float = (profile.backpedal_bob_amp if is_backpedaling else profile.walk_bob_amp) * boost_mult
			_current_lift = absf(sin(cyc * TAU)) * amp
			var step: int = int(floor(cyc * 2.0)) % 2
			if step != _last_step:
				_last_step = step
				impulse_squash(Vector2(1.035, 0.965))
				step_triggered.emit(step)
			var vx: float = clampf(velocity.x / maxf(move_speed_ref, 1.0), -1.0, 1.0)
			var l_amp: float = (profile.backpedal_lean_amp if is_backpedaling else profile.walk_lean_amp) * boost_mult
			_current_lean = vx * l_amp + sin(cyc * TAU) * profile.walk_rock_amp * drawn
		else:
			var amp_s: float = (profile.backpedal_bob_amp if is_backpedaling else profile.walk_bob_amp) * boost_mult
			_current_lift = absf(sin(_walk_t * 2.6)) * amp_s
			var vx_s: float = clampf(velocity.x / maxf(move_speed_ref, 1.0), -1.0, 1.0)
			_current_lean = vx_s * profile.walk_lean_amp * boost_mult + sin(_walk_t * 2.6) * 0.035
		_current_sway_px = profile.walk_sway_px * boost_mult
		_current_push = 0.0
		_current_twist = 0.0
	else:
		_last_step = -1
		_current_push = 0.0
		_current_twist = 0.0
		_current_lift = 0.0
		_current_lean = sin(_walk_t * 0.55) * (0.018 * boost_mult)
		_current_sway_px = profile.idle_sway_px * boost_mult


func impact_frame_for(anim_name: String, total_frames: int) -> int:
	for key in profile.impact_frames:
		if anim_name.begins_with(String(key)):
			return clampi(int(profile.impact_frames[key]), 1, maxi(total_frames - 1, 1))
	return clampi(total_frames / 2, 1, maxi(total_frames - 1, 1))


# `action_push` desloca a raiz na horizontal (entrar no golpe), `action_twist` gira o
# tronco e `action_sway` mantém o balanço orgânico vivo DURANTE a ação — antes ele era
# desligado justamente no quadro do golpe, deixando o corpo mecânico.
func set_action_pose(anim_name: String, progress: float, hit_frac: float, move_cfg: Dictionary = {}, action_lean: float = 0.0, action_lift: float = 0.0, flip_override: int = -1, action_push: float = 0.0, action_twist: float = 0.0, action_sway: float = 0.0, chained: bool = false) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	sprite.flip_h = facing_left if flip_override < 0 else (flip_override == 1)
	if sprite.sprite_frames.has_animation(anim_name) and sprite.animation != anim_name:
		sprite.play(anim_name)
	sprite.speed_scale = 0.0
	_last_step = -1

	var n: int = sprite.sprite_frames.get_frame_count(sprite.animation)
	if n > 1:
		var p: float = clampf(progress, 0.0, 1.0)
		var mf: int = 0
		if anim_name.ends_with("spin"):
			mf = clampi(int(p * n), 0, n - 1)
		else:
			var k: int = impact_frame_for(anim_name, n)
			var h: float = clampf(hit_frac, 0.08, 0.92)
			var windup_pow: float = float(move_cfg.get("windup_pow", 1.8))
			var hold_ratio: float = float(move_cfg.get("hold_ratio", 0.40))
			if p < h:
				var q: float = p / h
				var min_f: int = 1 if (chained and k >= 2) else 0
				mf = clampi(min_f + int(pow(q, windup_pow) * float(k - min_f)), min_f, k - 1)
			else:
				var hold_end: float = h + (1.0 - h) * hold_ratio
				if p < hold_end or k >= n - 1:
					mf = k
				else:
					var r: float = (p - hold_end) / maxf(1.0 - hold_end, 0.01)
					var r_ease: float = 1.0 - pow(1.0 - r, 1.35)
					mf = clampi(k + 1 + int(r_ease * float(n - 1 - k)), k + 1, n - 1)
		if sprite.frame != mf:
			sprite.frame = mf
	sync_frame_anchor()

	_current_lift = action_lift
	_current_lean = action_lean
	_current_push = action_push
	_current_twist = action_twist
	_current_sway_px = action_sway


func set_manual_frame(anim_name: String, frame_idx: int, lift: float = 0.0, lean: float = 0.0, flip_override: int = -1) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	sprite.flip_h = facing_left if flip_override < 0 else (flip_override == 1)
	if sprite.sprite_frames.has_animation(anim_name) and sprite.animation != anim_name:
		sprite.play(anim_name)
	sprite.speed_scale = 0.0
	var fc: int = sprite.sprite_frames.get_frame_count(sprite.animation)
	if fc > 0:
		var mf: int = clampi(frame_idx, 0, fc - 1)
		if sprite.frame != mf:
			sprite.frame = mf
	sync_frame_anchor()
	_current_lift = lift
	_current_lean = lean
	_current_sway_px = 0.0


func tick(delta: float, is_moving: bool, is_action_active: bool, extra_scale: Vector2, tint: Color, outline_w: float, outline_col: Color, rim_col: Color, flashes_enabled: bool = true, breath_mult: float = 1.0) -> void:
	var dt: float = minf(delta, 0.033)
	_walk_t += delta * (profile.idle_breath_speed * (3.2 if is_moving else 1.0))

	# Integração semi-implícita das molas amortecidas
	var k_sp: float = profile.spring_stiffness
	var d_sp: float = profile.spring_damping
	var sq_acc: Vector2 = (Vector2.ONE - _squash) * k_sp - _squash_vel * d_sp
	_squash_vel += sq_acc * dt
	_squash += _squash_vel * dt

	var rec_acc: Vector2 = -_recoil * (k_sp * 1.15) - _recoil_vel * (d_sp * 1.1)
	_recoil_vel += rec_acc * dt
	_recoil += _recoil_vel * dt

	var ln_acc: float = -_lean_kick * k_sp - _lean_vel * d_sp
	_lean_vel += ln_acc * dt
	_lean_kick += _lean_vel * dt

	# Shudder de impacto
	var jitter := Vector2.ZERO
	if _shudder_t > 0.0:
		_shudder_t = maxf(0.0, _shudder_t - delta)
		var env: float = _shudder_t / maxf(_shudder_dur, 0.001)
		var osc: float = sin(_shudder_t * 145.0)
		var perp := Vector2(-_shudder_dir.y, _shudder_dir.x)
		jitter = (_shudder_dir * 0.6 + perp * 0.8) * (osc * _shudder_amp * env)
		if _shudder_t <= 0.0:
			_shudder_amp = 0.0

	# Flashes
	_white_flash = maxf(0.0, _white_flash - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)

	# Posição, inclinação e escala no body_pivot
	if body_pivot != null:
		body_pivot.rotation = clampf(_current_twist, -0.26, 0.26)
		body_pivot.skew = clampf(_current_lean + _lean_kick, -0.35, 0.35)
		# Numa AÇÃO a pose é autorada quadro a quadro (curva de act), então o corpo
		# segue direto: suavizar aqui fazia o alvo decair antes de o corpo chegar nele
		# — a afundada do golpe simplesmente não aparecia na tela.
		# Na locomoção o amortecimento continua, que é o que dá o balanço do passo.
		var target_y: float
		var target_x: float
		if is_action_active:
			target_y = -_current_lift
			target_x = _current_push
		else:
			target_y = lerpf(body_pivot.position.y - _recoil.y * 0.5, -_current_lift, 1.0 - exp(-22.0 * delta))
			target_x = lerpf(body_pivot.position.x, _current_push, 1.0 - exp(-30.0 * delta))
		body_pivot.position = Vector2(target_x + _recoil.x + jitter.x, target_y + _recoil.y * 0.5 + jitter.y)

		var breath: float = 1.0
		if not is_moving and not is_action_active:
			breath = 1.0 + sin(_walk_t * 1.1) * (profile.idle_breath_amp * breath_mult)
		body_pivot.scale = Vector2(
			(_squash.x / breath) * extra_scale.x,
			(_squash.y * breath) * extra_scale.y
		)

	# Sombra acompanha altura e escala
	if shadow != null:
		var lift_now: float = maxf(0.0, -body_pivot.position.y) if body_pivot != null else 0.0
		var sh: float = 1.0 - clampf(lift_now / 42.0, 0.0, 0.35)
		shadow.scale = Vector2(sh * extra_scale.x, sh * extra_scale.y)
	if cast_shadow != null and is_instance_valid(cast_shadow):
		var lift_cs: float = maxf(0.0, -body_pivot.position.y) if body_pivot != null else 0.0
		var sh_cs: float = 1.0 - clampf(lift_cs / 52.0, 0.0, 0.30)
		cast_shadow.scale = Vector2(profile.sprite_scale * 1.04 * sh_cs * extra_scale.x, profile.sprite_scale * 0.46 * sh_cs * extra_scale.y)

	# Shader uniforms (dirty-checked para evitar set_shader_parameter redundante em 60+ entidades)
	if entity_material != null:
		_set_mat_param(&"tint_color", tint)
		_set_mat_param(&"outline_width", outline_w)
		_set_mat_param(&"outline_color", outline_col)
		_set_mat_param(&"rim_color", rim_col)

		if _white_flash > 0.0:
			var wf: float = (_white_flash / _white_flash_dur) * (1.0 if flashes_enabled else 0.45)
			_set_mat_param(&"flash_amount", clampf(wf, 0.0, 1.0))
			_set_mat_param(&"flash_color", Color(1.0, 0.97, 0.9, 1.0))
		elif _hit_flash > 0.0:
			var hf: float = clampf(_hit_flash / _hit_flash_dur, 0.0, 1.0) * (0.9 if flashes_enabled else 0.5)
			_set_mat_param(&"flash_amount", hf)
			_set_mat_param(&"flash_color", _hit_flash_color)
		else:
			_set_mat_param(&"flash_amount", 0.0)

		# Smear direcional no shader (convertido para espaço UV do atlas atual)
		if _smear_t > 0.0:
			_smear_t = maxf(0.0, _smear_t - delta)
			var sm_env: float = _smear_t / maxf(_smear_dur, 0.001)
			var tex_size := _current_atlas_size()
			var local_dir := Vector2(-_smear_world_dir.x if (sprite != null and sprite.flip_h) else _smear_world_dir.x, _smear_world_dir.y)
			var sm_uv := Vector2(local_dir.x * _smear_px / maxf(tex_size.x, 1.0), local_dir.y * _smear_px / maxf(tex_size.y, 1.0))
			entity_material.set_shader_parameter("smear_vec", sm_uv * sm_env)
			_set_mat_param(&"smear_alpha", 0.72 * sm_env)
			entity_material.set_shader_parameter("smear_color", _smear_color)
		else:
			_set_mat_param(&"smear_alpha", 0.0)

		# Micro-sway acima da cintura — vale TAMBÉM durante a ação: é o que dá
		# continuidade orgânica à capa e ao cabelo no meio da conjuração.
		if _current_sway_px > 0.001:
			var f_size := _current_frame_size()
			var sw_uv: float = _current_sway_px / maxf(f_size.x, 1.0)
			_set_mat_param(&"sway_amount", sw_uv)
			entity_material.set_shader_parameter("sway_phase", _walk_t)
		else:
			_set_mat_param(&"sway_amount", 0.0)


func _set_mat_param(param: StringName, val: Variant) -> void:
	if _mat_cache.has(param) and _mat_cache[param] == val:
		return
	_mat_cache[param] = val
	entity_material.set_shader_parameter(param, val)


func _current_frame_size() -> Vector2:
	if sprite == null or sprite.sprite_frames == null:
		return Vector2(160.0, 208.0)
	var key: String = String(sprite.animation)
	if _anim_frame_sizes.has(key):
		return _anim_frame_sizes[key]
	var sf: SpriteFrames = sprite.sprite_frames
	if not sf.has_animation(sprite.animation) or sf.get_frame_count(sprite.animation) <= 0:
		return Vector2(160.0, 208.0)
	var ftex: Texture2D = sf.get_frame_texture(sprite.animation, clampi(sprite.frame, 0, sf.get_frame_count(sprite.animation) - 1))
	var sz: Vector2 = ftex.get_size() if ftex != null else Vector2(160.0, 208.0)
	_anim_frame_sizes[key] = sz
	return sz


func _current_atlas_size() -> Vector2:
	if sprite == null or sprite.sprite_frames == null:
		return Vector2(1024.0, 208.0)
	var key: String = String(sprite.animation)
	if _anim_atlas_sizes.has(key):
		return _anim_atlas_sizes[key]
	var sf: SpriteFrames = sprite.sprite_frames
	if not sf.has_animation(sprite.animation) or sf.get_frame_count(sprite.animation) <= 0:
		return Vector2(1024.0, 208.0)
	var ftex: Texture2D = sf.get_frame_texture(sprite.animation, clampi(sprite.frame, 0, sf.get_frame_count(sprite.animation) - 1))
	var sz: Vector2
	if ftex is AtlasTexture and (ftex as AtlasTexture).atlas != null:
		sz = (ftex as AtlasTexture).atlas.get_size()
	else:
		sz = ftex.get_size() if ftex != null else Vector2(256.0, 208.0)
	_anim_atlas_sizes[key] = sz
	return sz


func spawn_ghost(world_parent: Node, world_pos: Vector2, color: Color = Color(-1, 0, 0, 0), lifetime: float = 0.2, y_bias: float = -1.0) -> void:
	if world_parent == null or not is_instance_valid(world_parent):
		return
	if sprite == null or sprite.sprite_frames == null:
		return
	var sf: SpriteFrames = sprite.sprite_frames
	if not sf.has_animation(sprite.animation) or sf.get_frame_count(sprite.animation) <= 0:
		return
	var ftex: Texture2D = sf.get_frame_texture(sprite.animation, clampi(sprite.frame, 0, sf.get_frame_count(sprite.animation) - 1))
	if ftex == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = ftex
	ghost.flip_h = sprite.flip_h
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.scale = sprite.scale * body_pivot.scale
	ghost.skew = body_pivot.skew
	ghost.offset = sprite.offset
	ghost.modulate = profile.ghost_color if color.r < 0.0 else color
	ghost.material = EnvUtil.additive_material()
	world_parent.add_child(ghost)
	ghost.global_position = world_pos + body_pivot.position + Vector2(0.0, y_bias)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, lifetime).set_ease(Tween.EASE_OUT)
	tw.tween_callback(ghost.queue_free)


func play_death_fall(side: float, world_parent: Node, world_pos: Vector2, dust_color: Color, on_land: Callable = Callable()) -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	if cast_shadow != null and is_instance_valid(cast_shadow):
		cast_shadow.visible = false
	sprite.speed_scale = 0.0
	body_pivot.skew = 0.0
	if entity_material != null:
		_mat_cache.clear()
		entity_material.set_shader_parameter("flash_amount", 1.0)
		entity_material.set_shader_parameter("flash_color", Color(1.0, 0.97, 0.9, 1.0))
		entity_material.set_shader_parameter("outline_width", 0.0)
		entity_material.set_shader_parameter("rim_color", Color(1, 1, 1, 0))
		entity_material.set_shader_parameter("smear_alpha", 0.0)
		entity_material.set_shader_parameter("sway_amount", 0.0)
	var fall_rot: float = -PI * 0.5 * side
	var tw: Tween = create_tween()
	_death_tween = tw
	tw.tween_interval(0.06)
	tw.tween_callback(func():
		if entity_material != null:
			entity_material.set_shader_parameter("flash_color", Color(1.0, 0.3, 0.28, 1.0))
			entity_material.set_shader_parameter("flash_amount", 0.6)
	)
	tw.tween_property(body_pivot, "position", Vector2(-side * 6.0, -12.0), 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(body_pivot, "rotation", fall_rot * 0.25, 0.14)
	tw.tween_property(body_pivot, "position", Vector2(-side * 16.0, 0.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(body_pivot, "rotation", fall_rot, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var wp_ref: WeakRef = weakref(world_parent) if world_parent != null else null
	tw.tween_callback(func():
		var wp: Variant = wp_ref.get_ref() if wp_ref != null else null
		if wp != null and is_instance_valid(wp):
			EnvUtil.make_dust_burst(wp, world_pos + Vector2(-side * 40.0, 0.0), Vector2.UP, dust_color, 12)
		if on_land.is_valid():
			on_land.call()
	)
	tw.tween_property(body_pivot, "rotation", fall_rot * 0.9, 0.07).set_ease(Tween.EASE_OUT)
	tw.tween_property(body_pivot, "rotation", fall_rot, 0.1).set_ease(Tween.EASE_IN)
	tw.tween_method(func(v: float):
		if entity_material != null:
			entity_material.set_shader_parameter("flash_amount", v)
	, 0.6, 0.0, 0.3)
	tw.parallel().tween_property(sprite, "modulate", Color(0.62, 0.5, 0.5, 0.92), 0.7)
	if shadow != null:
		tw.parallel().tween_property(shadow, "scale", Vector2(1.6, 0.8), 0.4)


func play_death_dissolve(edge_color: Color = Color(1.0, 0.45, 0.15, 1.0), duration: float = 0.35, on_done: Callable = Callable()) -> void:
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	if cast_shadow != null and is_instance_valid(cast_shadow):
		cast_shadow.visible = false
	if sprite != null:
		sprite.speed_scale = 0.0
	if body_pivot != null:
		body_pivot.scale = Vector2(1.28, 0.78)
		var pop: Tween = create_tween()
		pop.tween_property(body_pivot, "scale", Vector2(0.92, 1.08), 0.08)
		pop.tween_property(body_pivot, "scale", Vector2.ONE, 0.1)
	if entity_material != null:
		_mat_cache.clear()
		entity_material.set_shader_parameter("smear_alpha", 0.0)
		entity_material.set_shader_parameter("sway_amount", 0.0)
		entity_material.set_shader_parameter("dissolve_edge_color", edge_color)
		entity_material.set_shader_parameter("flash_amount", 1.0)
		entity_material.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0, 1.0))
	var tw: Tween = create_tween()
	_death_tween = tw
	if entity_material != null:
		tw.tween_method(func(v: float):
			if entity_material != null:
				entity_material.set_shader_parameter("dissolve_amount", v)
		, 0.0, 1.0, duration)
		tw.parallel().tween_method(func(v: float):
			if entity_material != null:
				entity_material.set_shader_parameter("flash_amount", v)
		, 1.0, 0.0, 0.16)
	else:
		tw.tween_property(self, "modulate:a", 0.0, duration)
	if shadow != null:
		tw.parallel().tween_property(shadow, "modulate:a", 0.0, duration * 0.85)
	if on_done.is_valid():
		tw.tween_callback(on_done)
