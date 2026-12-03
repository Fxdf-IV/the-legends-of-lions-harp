# scripts/tavern/training_dummy.gd
# Boneco de treino da Taverna para testar combos, cancelamentos, troca crítica e DPS antes da dungeon.
class_name TrainingDummy
extends StaticBody2D

var radius: float = 20.0
var dead: bool = false
var _rig: CharacterRig2D
var _dps_label: Label
var _hits: Array = []   # Array de {"t": float, "dmg": float}
var _last_dmg: int = 0
var _last_crit: bool = false
var _last_hit_at: float = -10.0
var peak_dps: float = 0.0
var crit_hits: int = 0
var _elapsed: float = 0.0
var _burn_t: float = 0.0
var _burn_dmg: float = 0.0
var _burn_tick: float = 0.0
var _vuln_t: float = 0.0
var _plasma_t: float = 0.0
var _chill_t: float = 0.0
var _poison_t: float = 0.0
var _poison_dmg: float = 0.0
var _poison_tick: float = 0.0
var _poison_amp: float = 0.0
var _stun_t: float = 0.0
var _frost_mark_t: float = 0.0
var _acid_mark_t: float = 0.0


func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 4
	collision_mask = 0
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	col.shape = shape
	add_child(col)

	var p := CharacterAnimProfile.new()
	p.sprite_scale = 1.0
	p.shadow_radius = 22.0
	p.shadow_alpha = 0.45
	p.default_cols = 1
	p.direction_mode = "1dir_flip"
	p.idle_breath_amp = 0.012
	p.idle_breath_speed = 1.8
	p.spring_stiffness = 280.0
	p.spring_damping = 14.0

	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(p)
	var tex: Texture2D = _build_dummy_texture()
	_rig.add_static_sprite("idle", tex)
	if _rig.sprite != null:
		_rig.sprite.play("idle")
		_rig.sync_frame_anchor()

	_dps_label = Label.new()
	_dps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dps_label.position = Vector2(-120, -108)
	_dps_label.custom_minimum_size = Vector2(240, 24)
	_dps_label.add_theme_font_size_override("font_size", 14)
	_dps_label.add_theme_color_override("font_color", UIKit.C_GOLD)
	_dps_label.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02))
	_dps_label.add_theme_constant_override("outline_size", 4)
	_dps_label.visible = false
	add_child(_dps_label)


func _build_dummy_texture() -> ImageTexture:
	var w: int = 44
	var h: int = 76
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var wood := Color(0.45, 0.28, 0.16)
	var wood_dark := Color(0.30, 0.18, 0.10)
	var straw := Color(0.82, 0.68, 0.35)
	var sack := Color(0.70, 0.56, 0.34)
	var rope := Color(0.52, 0.36, 0.20)
	# Poste vertical e base
	for y in range(44, 74):
		for x in range(19, 25):
			img.set_pixel(x, y, wood if x < 23 else wood_dark)
	for x in range(12, 32):
		img.set_pixel(x, 73, wood_dark)
		img.set_pixel(x, 74, wood_dark)
	# Travessa de braços
	for y in range(28, 33):
		for x in range(5, 39):
			img.set_pixel(x, y, wood if y < 31 else wood_dark)
	# Tronco de saco de estopa
	for y in range(22, 50):
		for x in range(14, 30):
			var edge: bool = x == 14 or x == 29 or y == 22 or y == 49
			img.set_pixel(x, y, rope if edge else (straw if (x + y) % 5 == 0 else sack))
	# Cabeça redonda
	for y in range(6, 21):
		for x in range(15, 29):
			var d: float = Vector2(x - 21.5, y - 13.5).length()
			if d <= 6.8:
				img.set_pixel(x, y, rope if d > 5.4 else sack)
	# Alvo pintado no peito (vermelho)
	for y in range(30, 40):
		for x in range(18, 26):
			var d2: float = Vector2(x - 21.5, y - 34.5).length()
			if d2 < 3.8:
				img.set_pixel(x, y, Color(0.86, 0.24, 0.20) if d2 > 1.7 else UIKit.C_GOLD)
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_elapsed += delta
	if _vuln_t > 0.0:
		_vuln_t -= delta
	if _plasma_t > 0.0:
		_plasma_t -= delta
	if _chill_t > 0.0:
		_chill_t -= delta
	if _stun_t > 0.0:
		_stun_t -= delta
	if _frost_mark_t > 0.0:
		_frost_mark_t -= delta
	if _acid_mark_t > 0.0:
		_acid_mark_t -= delta
	if _poison_t > 0.0:
		_poison_t -= delta
		_poison_tick -= delta
		if _poison_tick <= 0.0:
			_poison_tick = 0.5
			take_hit(_poison_dmg, {"color": Color(0.5, 0.95, 0.35)})
		if _poison_t <= 0.0:
			_poison_amp = 0.0
	if _burn_t > 0.0:
		_burn_t -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			take_hit(_burn_dmg, {"color": Color(1.0, 0.55, 0.2)})

	# Limpa hits fora da janela de 3s
	while not _hits.is_empty() and _elapsed - float(_hits[0]["t"]) > 3.0:
		_hits.pop_front()

	if _rig != null:
		var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
		var out_w: float = 1.6 if _plasma_t > 0.0 else 0.0
		var out_col: Color = Color(0.88, 0.38, 1.0, 0.95) if _plasma_t > 0.0 else Color.WHITE
		var rim: Color = Color(1.0, 0.5, 0.2, 0.35) if _burn_t > 0.0 else Color(1, 1, 1, 0)
		_rig.tick(delta, false, false, Vector2.ONE, Color.WHITE, out_w, out_col, rim, flashes_on, 1.0)

	if _elapsed - _last_hit_at <= 4.0 and not _hits.is_empty():
		var total: float = 0.0
		for h in _hits:
			total += float(h["dmg"])
		var span: float = maxf(0.8, minf(3.0, _elapsed - float(_hits[0]["t"])))
		var dps: int = int(round(total / span))
		peak_dps = maxf(peak_dps, float(dps))
		_dps_label.text = "DPS %d · Pico %d · Últ %d%s" % [dps, int(round(peak_dps)), _last_dmg, "!" if _last_crit else ""]
		_dps_label.visible = true
	else:
		peak_dps = 0.0
		crit_hits = 0
		_dps_label.visible = false


func get_damage_taken_mult() -> float:
	return (1.3 if _vuln_t > 0.0 else 1.0) * (1.0 + _poison_amp)


func take_hit(amount: float, info: Dictionary = {}) -> float:
	var dmg: float = amount * get_damage_taken_mult()
	var crit: bool = bool(info.get("crit", false))
	var kb: Vector2 = info.get("knockback", Vector2.ZERO)
	var from_dir: Vector2 = kb.normalized() if kb.length() > 1.0 else Vector2.RIGHT
	_hits.append({"t": _elapsed, "dmg": dmg})
	_last_dmg = int(round(dmg))
	_last_crit = crit
	_last_hit_at = _elapsed
	if crit:
		crit_hits += 1
	if _rig != null:
		_rig.trigger_white_flash(0.08)
		_rig.impulse_squash(Vector2(1.22, 0.80))
		_rig.impulse_lean(from_dir.x * 0.22)
		_rig.trigger_shudder(3.6, 0.14, from_dir)
	var col: Color = Color(1.0, 0.85, 0.3) if crit else info.get("color", Color.WHITE)
	if get_parent() != null:
		FloatText.spawn(get_parent(), global_position + Vector2(0, -68), ("%d!" if crit else "%d") % _last_dmg, col, 22 if crit else 16)
		PixelFX.spawn(get_parent(), "crit-hit" if crit else "hit-spark", global_position + Vector2(0, -38), {
			"rotation": 0.0 if crit else from_dir.angle(),
			"scale": Vector2(0.8, 0.8),
			"speed_scale": 1.65,
			"z_index": 7,
		})
	return dmg


func apply_burn(damage_per_tick: float, duration: float) -> void:
	_burn_dmg = maxf(_burn_dmg, damage_per_tick)
	_burn_t = maxf(_burn_t, duration)


func apply_vulnerable(duration: float) -> void:
	_vuln_t = maxf(_vuln_t, duration)


func mark_plasma(duration: float = 6.0) -> void:
	_plasma_t = duration


func is_plasma_marked() -> bool:
	return _plasma_t > 0.0


func clear_plasma() -> void:
	_plasma_t = 0.0


func apply_chill(_slow_frac: float, duration: float) -> void:
	_chill_t = maxf(_chill_t, duration)


func apply_poison(damage_per_tick: float, amp_frac: float, duration: float) -> void:
	_poison_dmg = maxf(_poison_dmg, damage_per_tick)
	_poison_amp = maxf(_poison_amp, amp_frac)
	_poison_t = maxf(_poison_t, duration)


func apply_stun(duration: float) -> void:
	_stun_t = maxf(_stun_t, duration)


func is_stunned() -> bool:
	return _stun_t > 0.0


func mark_frost(duration: float = 6.0) -> void:
	_frost_mark_t = duration


func is_frost_marked() -> bool:
	return _frost_mark_t > 0.0


func clear_frost() -> void:
	_frost_mark_t = 0.0


func mark_acid(duration: float = 6.0) -> void:
	_acid_mark_t = duration


func is_acid_marked() -> bool:
	return _acid_mark_t > 0.0


func clear_acid() -> void:
	_acid_mark_t = 0.0
