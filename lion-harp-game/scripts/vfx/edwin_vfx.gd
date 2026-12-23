# scripts/vfx/edwin_vfx.gd
# Biblioteca central de VFX para Edwin (Mago de Magia Selvagem):
# conjuração violeta, Blink Arcano, Fluxo Arcano, Onda de Choque,
# 8 magias arcanas (GDD §6.2) e os 5 resultados do Surto de Magia Selvagem.
class_name EdwinVFX
extends RefCounted

const SHADER_MIRROR: Shader = preload("res://assets/shaders/arcane_mirror.gdshader")
const SHADER_GREASE: Shader = preload("res://assets/shaders/arcane_grease.gdshader")
const SHADER_WILD_AURA: Shader = preload("res://assets/shaders/arcane_wild_aura.gdshader")

const COL_WILD_VIOLET := Color(0.608, 0.427, 1.0, 1.0)    # #9B6DFF
const COL_WILD_LIGHT := Color(0.780, 0.651, 1.0, 1.0)     # #C7A6FF
const COL_WILD_CYAN := Color(0.514, 0.796, 0.831, 1.0)    # #83CBD4
const COL_FIRE := Color(0.933, 0.608, 0.333, 1.0)         # #EE9B55
const COL_CHILL := Color(0.420, 0.878, 0.745, 1.0)        # #6BE0BE

const PRISMATIC_COLORS: Array[Color] = [
	Color(0.91, 0.29, 0.37),
	Color(1.00, 0.54, 0.16),
	Color(1.00, 0.89, 0.42),
	Color(0.33, 0.73, 0.18),
	Color(0.36, 0.82, 0.73),
	Color(0.61, 0.43, 1.00),
	Color(0.95, 0.45, 0.88),
]


static var _cached_quad_tex: ImageTexture = null
static var _cached_mote_tex: ImageTexture = null


# ─── Aura de Magia Selvagem (presença persistente do Fluxo Arcano) ────────────
# Equivalente de Edwin à aura bestial de Azlan: materializa em runtime o "Ponto Focal
# Luminoso" violeta (<1%) do guia visual, com intensidade atada aos Acúmulos de Mana.
static func _quad_texture() -> ImageTexture:
	if _cached_quad_tex == null or not is_instance_valid(_cached_quad_tex):
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_cached_quad_tex = ImageTexture.create_from_image(img)
	return _cached_quad_tex


static func _mote_texture() -> ImageTexture:
	if _cached_mote_tex == null or not is_instance_valid(_cached_mote_tex):
		var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		img.set_pixel(1, 1, Color.WHITE)
		img.set_pixel(0, 1, Color(1, 1, 1, 0.5))
		img.set_pixel(2, 1, Color(1, 1, 1, 0.5))
		img.set_pixel(1, 0, Color(1, 1, 1, 0.5))
		img.set_pixel(1, 2, Color(1, 1, 1, 0.5))
		_cached_mote_tex = ImageTexture.create_from_image(img)
	return _cached_mote_tex


static func create_wild_aura(body_pivot: Node2D, is_dwarf: bool = false) -> Dictionary:
	if body_pivot == null or not is_instance_valid(body_pivot):
		return {}

	var quad_tex: ImageTexture = _quad_texture()
	var center_y: float = -40.0 if is_dwarf else -52.0
	var w_mult: float = 1.18 if is_dwarf else 1.0

	# Halo violeta rente ao chão (substitui o draw_arc plano do Fluxo Arcano)
	var ground_glow := Sprite2D.new()
	ground_glow.name = "ArcaneGroundGlow"
	ground_glow.texture = LightUtil.radial_texture()
	ground_glow.position = Vector2(0.0, -3.0)
	ground_glow.scale = Vector2(0.92 * w_mult, 0.34)
	ground_glow.z_index = -2
	ground_glow.material = EnvUtil.additive_material()
	ground_glow.modulate = Color(COL_WILD_VIOLET.r, COL_WILD_VIOLET.g, COL_WILD_VIOLET.b, 0.0)
	ground_glow.visible = false
	body_pivot.add_child(ground_glow)

	# Camada traseira: filetes arcanos orbitando a capa e o grimório
	var back_mat := ShaderMaterial.new()
	back_mat.shader = SHADER_WILD_AURA
	back_mat.set_shader_parameter("intensity", 0.0)
	back_mat.set_shader_parameter("front_layer", 0.0)
	back_mat.set_shader_parameter("speed_scale", 1.05)
	var back_aura := Sprite2D.new()
	back_aura.name = "ArcaneBackAura"
	back_aura.texture = quad_tex
	back_aura.position = Vector2(0.0, center_y)
	back_aura.scale = Vector2(16.0 * w_mult, 20.0 if is_dwarf else 23.0)   # ~64x92 px, dentro da silhueta de ~88 px
	back_aura.z_index = -1
	back_aura.material = back_mat
	back_aura.visible = false
	body_pivot.add_child(back_aura)

	# Camada frontal rala: centelhas sobre mãos nuas e bandoleira de poções
	var front_mat := ShaderMaterial.new()
	front_mat.shader = SHADER_WILD_AURA
	front_mat.set_shader_parameter("intensity", 0.0)
	front_mat.set_shader_parameter("front_layer", 1.0)
	front_mat.set_shader_parameter("speed_scale", 1.32)
	var front_wisps := Sprite2D.new()
	front_wisps.name = "ArcaneFrontWisps"
	front_wisps.texture = quad_tex
	front_wisps.position = Vector2(0.0, center_y)
	front_wisps.scale = Vector2(14.0 * w_mult, 18.0 if is_dwarf else 21.0)
	front_wisps.z_index = 2
	front_wisps.material = front_mat
	front_wisps.visible = false
	body_pivot.add_child(front_wisps)

	# Motes de mana orbitando o torso (contagem reflete os Acúmulos do Fluxo Arcano)
	var motes := CPUParticles2D.new()
	motes.name = "ArcaneManaMotes"
	motes.texture = _mote_texture()
	motes.position = Vector2(0.0, center_y + 6.0)
	motes.z_index = 2
	motes.amount = 16
	motes.lifetime = 1.05
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(18.0 * w_mult, 20.0)
	motes.direction = Vector2(0.0, -1.0)
	motes.spread = 42.0
	motes.gravity = Vector2(0.0, -22.0)
	motes.initial_velocity_min = 8.0
	motes.initial_velocity_max = 26.0
	motes.scale_amount_min = 0.7
	motes.scale_amount_max = 1.5
	motes.emitting = false
	var mote_grad := Gradient.new()
	mote_grad.colors = PackedColorArray([
		Color(COL_WILD_LIGHT.r, COL_WILD_LIGHT.g, COL_WILD_LIGHT.b, 0.95),
		Color(COL_WILD_VIOLET.r, COL_WILD_VIOLET.g, COL_WILD_VIOLET.b, 0.75),
		Color(COL_WILD_VIOLET.r, COL_WILD_VIOLET.g, COL_WILD_VIOLET.b, 0.0),
	])
	mote_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	motes.color_ramp = mote_grad
	body_pivot.add_child(motes)

	return {
		"ground_glow": ground_glow,
		"back_aura": back_aura,
		"front_wisps": front_wisps,
		"back_mat": back_mat,
		"front_mat": front_mat,
		"motes": motes,
		"intensity": 0.0,
		"surge_boost": 0.0,
		"chaos": 0.0,
		"trail": Vector2.ZERO,
	}


static func pulse_wild_aura(ctx: Dictionary, strength: float = 1.0) -> void:
	if ctx.is_empty():
		return
	ctx["surge_boost"] = maxf(float(ctx.get("surge_boost", 0.0)), clampf(strength, 0.0, 1.8))


# `charge_ratio` = Acúmulos de Mana / teto; `chaos_target` sobe no Surto e na Forma Anão.
static func update_wild_aura(ctx: Dictionary, delta: float, charge_ratio: float, empowered: bool, chaos_target: float, velocity: Vector2) -> void:
	if ctx.is_empty():
		return
	var ratio: float = clampf(charge_ratio, 0.0, 1.0)
	# Abaixo de 1 acúmulo a aura fica apagada; cheia (ou em Surto) ela domina a silhueta.
	var target_i: float = 0.0 if ratio <= 0.01 else lerpf(0.28, 0.85, ratio)
	if empowered:
		target_i = 1.0
	target_i = maxf(target_i, chaos_target * 0.9)
	var rate: float = 5.0 if target_i > float(ctx.get("intensity", 0.0)) else 3.0
	var cur_i: float = lerpf(float(ctx.get("intensity", 0.0)), target_i, minf(1.0, delta * rate))
	if target_i <= 0.0 and cur_i < 0.015:
		cur_i = 0.0
	ctx["intensity"] = cur_i

	var boost: float = maxf(0.0, float(ctx.get("surge_boost", 0.0)) - delta * 2.4)
	ctx["surge_boost"] = boost
	var cur_chaos: float = lerpf(float(ctx.get("chaos", 0.0)), clampf(chaos_target, 0.0, 1.0), minf(1.0, delta * 4.0))
	ctx["chaos"] = cur_chaos

	var raw_trail := Vector2(
		clampf(-velocity.x / 300.0, -1.2, 1.2),
		clampf(-velocity.y / 300.0, -0.8, 0.8)
	)
	var cur_trail: Vector2 = ctx.get("trail", Vector2.ZERO).lerp(raw_trail, minf(1.0, delta * 9.0))
	ctx["trail"] = cur_trail

	var visible_now: bool = cur_i > 0.01
	var back_aura: Sprite2D = ctx.get("back_aura")
	var front_wisps: Sprite2D = ctx.get("front_wisps")
	var ground_glow: Sprite2D = ctx.get("ground_glow")
	var back_mat: ShaderMaterial = ctx.get("back_mat")
	var front_mat: ShaderMaterial = ctx.get("front_mat")
	var motes: CPUParticles2D = ctx.get("motes")

	if back_aura != null and is_instance_valid(back_aura):
		back_aura.visible = visible_now
	if front_wisps != null and is_instance_valid(front_wisps):
		front_wisps.visible = visible_now
	if ground_glow != null and is_instance_valid(ground_glow):
		ground_glow.visible = visible_now
		if visible_now:
			var pt: float = Time.get_ticks_msec() * 0.001
			var breath: float = 0.86 + 0.14 * sin(pt * 5.8) + boost * 0.22
			var col: Color = COL_WILD_LIGHT if empowered else COL_WILD_VIOLET
			ground_glow.modulate = Color(col.r, col.g, col.b, 0.30 * cur_i * clampf(breath, 0.5, 1.4))
			var gs: float = 1.14 + 0.08 * sin(pt * 4.6) + boost * 0.16
			ground_glow.scale = Vector2(gs, gs * 0.38)

	if back_mat != null:
		back_mat.set_shader_parameter("intensity", cur_i)
		back_mat.set_shader_parameter("surge_boost", boost)
		back_mat.set_shader_parameter("chaos", cur_chaos)
		back_mat.set_shader_parameter("trail_offset", cur_trail)
	if front_mat != null:
		front_mat.set_shader_parameter("intensity", cur_i)
		front_mat.set_shader_parameter("surge_boost", boost * 0.8)
		front_mat.set_shader_parameter("chaos", cur_chaos)
		front_mat.set_shader_parameter("trail_offset", cur_trail)

	if motes != null and is_instance_valid(motes):
		motes.emitting = cur_i > 0.05
		# A quantidade de motes conta visualmente os Acúmulos de Mana da Passiva
		motes.amount = clampi(4 + int(round(ratio * 14.0)) + (6 if cur_chaos > 0.3 else 0), 4, 26)


# Mote que sobe até o peito a cada Acúmulo de Mana ganho (feedback da Passiva)
static func spawn_mana_mote(parent: Node, pos: Vector2, stack_index: int, cap: int) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ratio: float = clampf(float(stack_index) / maxf(float(cap), 1.0), 0.0, 1.0)
	var col: Color = COL_WILD_VIOLET.lerp(COL_WILD_LIGHT, ratio)
	BurstFX.spawn(parent, pos + Vector2(0, -46), col, 26.0 + 10.0 * ratio, 5 + int(ratio * 4.0), false, 0.26)
	LightUtil.flash_light(parent, pos + Vector2(0, -46), col, 0.42 + 0.26 * ratio, 0.85, 0.14)


# Estouro ao encher o Fluxo Arcano — avisa que a próxima Onda de Choque está dobrada
static func spawn_flow_ready(parent: Node, pos: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	PixelFX.spawn(parent, "wild-arcane-circle", pos, {
		"scale": Vector2(0.808, 0.602),
		"modulate": Color(1.2, 1.05, 1.45, 0.9),
		"loop": false,
		"speed_scale": 1.5,
		"z_index": 4,
	})
	BurstFX.spawn(parent, pos + Vector2(0, -44), COL_WILD_LIGHT, 72.0, 16, true, 0.38)
	LightUtil.flash_light(parent, pos + Vector2(0, -44), COL_WILD_LIGHT, 1.05, 1.5, 0.22)


# Brilho violeta nas mãos nuas no instante da conjuração (§2.2 — ponto focal <1%)
static func spawn_hand_focus(parent: Node, hand_pos: Vector2, color: Color = COL_WILD_VIOLET, strength: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var glow := Sprite2D.new()
	glow.texture = LightUtil.radial_texture()
	glow.material = EnvUtil.additive_material()
	glow.z_index = 6
	glow.modulate = Color(color.r, color.g, color.b, 0.0)
	glow.scale = Vector2(0.20, 0.20) * strength
	parent.add_child(glow)
	glow.global_position = hand_pos
	var tw: Tween = glow.create_tween()
	tw.tween_property(glow, "modulate:a", 0.75 * strength, 0.05)
	tw.parallel().tween_property(glow, "scale", Vector2(0.40, 0.40) * strength, 0.05)
	tw.tween_property(glow, "modulate:a", 0.0, 0.16)
	tw.parallel().tween_property(glow, "scale", Vector2(0.14, 0.14) * strength, 0.16)
	tw.tween_callback(glow.queue_free)


# Rastro de corpo inteiro no Blink Arcano: o próprio quadro atual de Edwin, esticado no trajeto
static func spawn_blink_trail(rig: CharacterRig2D, parent: Node, from_pos: Vector2, to_pos: Vector2, empowered: bool = false) -> int:
	if rig == null or not is_instance_valid(rig) or parent == null or not is_instance_valid(parent):
		return 0
	var dist: float = from_pos.distance_to(to_pos)
	if dist < 24.0:
		return 0
	var count: int = clampi(int(dist / 42.0), 2, 6)
	var spawned: int = 0
	for i in range(count):
		var t: float = float(i + 1) / float(count + 1)
		var p: Vector2 = from_pos.lerp(to_pos, t)
		var fade: float = 1.0 - t * 0.55
		var col := Color(COL_WILD_VIOLET.r, COL_WILD_VIOLET.g, COL_WILD_VIOLET.b, (0.46 if empowered else 0.34) * fade)
		if empowered:
			col = col.lerp(Color(COL_WILD_CYAN.r, COL_WILD_CYAN.g, COL_WILD_CYAN.b, col.a), t * 0.6)
		rig.spawn_ghost(parent, p, col, 0.16 + t * 0.12, -1.0)
		spawned += 1
	return spawned


# Poeira pesada dos passinhos apressados da Forma Anão
static func spawn_dwarf_step(parent: Node, pos: Vector2, dir: Vector2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	EnvUtil.make_dust_burst(parent, pos, -dir, Color(0.52, 0.42, 0.74, 0.44), 4)


# Carga de energia na mão. Toca no WINDUP (onde ela faz sentido) e só nas magias
# pesadas/de área — nunca no disparo, que foi o erro que gerou 5 orbes sobrepostos.
static func spawn_charge(parent: Node, pos: Vector2, color: Color = COL_WILD_VIOLET, windup_time: float = 0.2) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var spr: AnimatedSprite2D = PixelFX.spawn(parent, "wild-cast-orb", pos, {
		"pivot_override": Vector2(60.0, 46.0),
		"scale": Vector2(0.26, 0.26),
		"modulate": Color(color.r * 1.2, color.g * 1.2, color.b * 1.2, 0.85),
		"speed_scale": maxf(0.6, 1.6 / maxf(windup_time, 0.08) * 0.2),
		"loop": false,
		"z_index": 7,
	})
	if spr != null:
		# Some junto com a liberação: a carga não pode sobreviver ao golpe
		var tw: Tween = spr.create_tween()
		tw.tween_interval(maxf(windup_time - 0.05, 0.05))
		tw.tween_property(spr, "modulate:a", 0.0, 0.08)
		tw.tween_callback(spr.queue_free)


static func spawn_blink(parent: Node, from_pos: Vector2, to_pos: Vector2, empowered: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var sc: float = (1.15 if empowered else 0.92) * 0.47   # quadro 64x64 -> 136x96
	PixelFX.spawn(parent, "arcane-blink-burst", from_pos + Vector2(0, -24), {
		"scale": Vector2(sc, sc),
		"modulate": Color(1.1, 1.0, 1.35, 0.9),
		"speed_scale": 1.5,
		"z_index": 6,
	})
	PixelFX.spawn(parent, "arcane-blink-burst", to_pos + Vector2(0, -24), {
		"scale": Vector2(sc * 1.15, sc * 1.15),
		"modulate": Color(1.2, 1.25, 1.45, 1.0),
		"speed_scale": 1.35,
		"z_index": 7,
	})
	BurstFX.spawn(parent, to_pos + Vector2(0, -22), COL_WILD_CYAN if empowered else COL_WILD_VIOLET, 76.0 if empowered else 54.0, 14, true, 0.30)


static func spawn_shockwave(parent: Node, pos: Vector2, radius: float = 165.0, empowered: bool = false) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var sc: float = clampf(radius / 52.0, 1.6, 3.6) * 0.54   # quadro 112x64 -> 208x150
	PixelFX.spawn(parent, "arcane-shockwave", pos, {
		"scale": Vector2(sc, sc),
		"modulate": Color(1.4, 1.15, 1.6, 1.0) if empowered else Color(1.15, 1.15, 1.45, 0.95),
		"speed_scale": 1.25,
		"z_index": 5,
	})
	if empowered:
		PixelFX.spawn(parent, "wild-arcane-circle", pos, {
			"scale": Vector2(sc * 1.18, sc * 0.90),
			"modulate": Color(1.25, 1.05, 1.45, 0.85),
			"loop": false,
			"speed_scale": 1.8,
			"z_index": 4,
		})
	BurstFX.spawn(parent, pos + Vector2(0, -14), COL_WILD_LIGHT if empowered else COL_WILD_CYAN, radius, 26 if empowered else 18, true, 0.42)


# Labareda do Cone de Brasas: UMA língua de fogo presa a quem conjura, que varre o arco do
# golpe junto com a mão e se apaga antes do golpe seguinte. Solta no mundo, ela ficava para
# trás e o corpo entrava nela; nascendo na mão erguida, descia por cima do rosto.
const EMBER_META: StringName = &"ember_breath_fx"
const EMBER_LIFE: float = 0.34
const EMBER_NOZZLE := Vector2(16.0, 72.0)   # boca da chama dentro do quadro 160x116
const EMBER_TILT: float = 0.23              # a arte sobe ~13 graus em relação à horizontal


static func stop_ember_breath(caster: Node2D) -> void:
	if caster == null or not caster.has_meta(EMBER_META):
		return
	var old_fx: Variant = caster.get_meta(EMBER_META)
	caster.remove_meta(EMBER_META)
	if is_instance_valid(old_fx):
		(old_fx as Node).queue_free()


static func _spawn_ember_breath(parent: Node, origin: Vector2, facing: float, combo_index: int, caster: Node2D) -> void:
	var f_dir: Vector2 = Vector2.from_angle(facing)
	var finisher: bool = combo_index >= 2
	var host: Node = parent
	var pos: Vector2 = origin
	var z: int = 7
	if caster != null and is_instance_valid(caster):
		stop_ember_breath(caster)
		host = caster
		pos = caster.to_local(origin)
		# Fora da mira lateral a mão fica sobre o tronco: a boca vai para o contorno da silhueta
		if f_dir.y > 0.35:
			pos = Vector2(f_dir.x * 46.0, -34.0 + f_dir.y * 24.0)
		elif f_dir.y < -0.35:
			pos = Vector2(f_dir.x * 46.0, -42.0 + f_dir.y * 16.0)
			z = -1   # de costas, a chama fica atrás do corpo
	var flip: bool = f_dir.x < 0.0
	var tilt: float = -EMBER_TILT if flip else EMBER_TILT
	var sweep: float = (0.62 if finisher else 0.42) * (-1.0 if combo_index == 1 else 1.0)
	var full := Vector2(1.36, 1.30) if finisher else Vector2(1.08, 1.05)
	var spr: AnimatedSprite2D = PixelFX.spawn(host, "ember-breath", pos, {
		"rotation": facing + tilt - sweep,
		"pivot_override": EMBER_NOZZLE,
		"flip_v": flip,
		"loop": true,
		"additive": false,
		"modulate": Color(1.12, 1.06, 1.0, 1.0),
		"scale": full * Vector2(0.35, 0.55),
		"speed_scale": 1.6,
		"z_index": z,
	})
	if spr != null:
		if host == caster:
			caster.set_meta(EMBER_META, spr)
		var tw: Tween = spr.create_tween()
		tw.tween_property(spr, "scale", full, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spr, "rotation", facing + tilt + sweep, EMBER_LIFE - 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.14).set_delay(EMBER_LIFE - 0.14)
		tw.tween_callback(spr.queue_free)
	if finisher:
		# No piso, no centro da zona de brasas que o finalizador deixa
		var ground: Vector2 = (caster.global_position if host == caster else origin) + f_dir * 86.0
		PixelFX.spawn(parent, "bonfire-eruption", ground, {
			"scale": Vector2(0.62, 0.54),
			"modulate": Color(1.0, 0.95, 0.9, 0.9),
			"speed_scale": 2.2,
			"loop": false,
			"z_index": 1,
		})


# UM EFEITO HERÓI POR MAGIA + no máximo um acento de impacto (docs/GUIA_VFX_2D.md §4).
# Antes cada conjuração empilhava de 3 a 5 camadas concorrentes:
#   · um orbe de CARGA de 0,97 s tocado no instante da LIBERAÇÃO (semanticamente invertido,
#     e com a cadência de 0,18 s chegavam a 5 sobrepostos);
#   · no Míssil Arcano, o efeito `projectiles/magic-missile` — que é `once` e já contém
#     reunir + viajar + estourar — tocando PARADO na mão enquanto os projéteis de verdade
#     voavam com outro sprite: duas animações da mesma magia, ignorando uma à outra;
#   · feixes (`spawn_lance`) em magias de PROJÉTIL, afirmando hitscan;
#   · estouros num `dest` apenas PREVISTO, antes de o projétil chegar lá.
# Magias de projétil não desenham nada no disparo: quem conta a história é o corpo que voa
# (HeroProjectile.SHEET_BY_SPELL) e o impacto dele, no lugar onde realmente acertou.
static func spawn_spell_fx(parent: Node, spell_id: String, origin: Vector2, facing: float, target_pos: Vector2 = Vector2.ZERO, is_crit: bool = false, combo_index: int = 0, caster: Node2D = null) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var dest: Vector2 = target_pos if target_pos != Vector2.ZERO else origin + Vector2.from_angle(facing) * 180.0
	var f_dir: Vector2 = Vector2.from_angle(facing)
	match spell_id:
		"flame_dart":
			BurstFX.spawn(parent, origin + f_dir * 10.0, COL_FIRE, 26.0 if combo_index < 2 else 38.0, 5 if combo_index < 2 else 9, false, 0.16, "hit-spark")
		"arcane_missile":
			BurstFX.spawn(parent, origin, COL_WILD_LIGHT, 24.0 + float(combo_index) * 5.0, 5 + combo_index * 2, false, 0.16)
		"chromatic_orb":
			var c_orb: Color = [Color(1.0, 0.43, 0.23), COL_CHILL, COL_WILD_LIGHT][combo_index % 3]
			BurstFX.spawn(parent, origin + f_dir * 8.0, c_orb, 30.0 if combo_index < 2 else 44.0, 7, true, 0.20)
		"glacial_ray":
			var beam_len: float = maxf(origin.distance_to(dest), 60.0)
			var beam_sx: float = clampf(beam_len / 202.0, 0.50, 2.20)
			var peak_y: float = 0.86 if combo_index == 0 else (1.02 if combo_index == 1 else 1.24)
			var ray_spr: AnimatedSprite2D = PixelFX.spawn(parent, "glacial-spike-ray", origin, {
				"rotation": facing,
				"pivot_override": Vector2(30.0, 50.0),
				"flip_v": cos(facing) < 0.0,
				"loop": false,
				"scale": Vector2(beam_sx, 0.22),
				"speed_scale": 2.1,
				"z_index": 6,
			})
			if ray_spr != null:
				var tw_r: Tween = ray_spr.create_tween()
				tw_r.tween_property(ray_spr, "scale:y", peak_y, 0.04)
				tw_r.tween_interval(0.11)
				tw_r.tween_property(ray_spr, "scale:y", 0.05, 0.11)
				tw_r.tween_callback(ray_spr.queue_free)
			BurstFX.spawn(parent, dest, COL_WILD_CYAN, 54.0, 12, true, 0.30, "frost-bloom")
			if combo_index == 1:
				BurstFX.spawn(parent, origin.lerp(dest, 0.55), COL_WILD_CYAN, 42.0, 8, true, 0.25, "frost-bloom")
			elif combo_index >= 2:
				BurstFX.spawn(parent, origin.lerp(dest, 0.35), COL_WILD_CYAN, 44.0, 9, true, 0.25, "frost-bloom")
				BurstFX.spawn(parent, origin.lerp(dest, 0.68), COL_WILD_CYAN, 50.0, 11, true, 0.27, "frost-bloom")
		"ember_cone":
			_spawn_ember_breath(parent, origin, facing, combo_index, caster)
		"arcane_bonfire":
			# Anel de erupção inicial + chamas mágicas vivas (sem lenha) + runa no chão
			var erupt_sc: float = 0.82 if combo_index >= 2 else 0.68
			PixelFX.spawn(parent, "bonfire-eruption", dest, {
				"scale": Vector2(erupt_sc, erupt_sc),
				"speed_scale": 1.75,
				"loop": false,
				"z_index": 5,
			})
			if combo_index >= 2:
				var f_side: Vector2 = f_dir.orthogonal() * 46.0
				for sgn_b in [-1.0, 1.0]:
					PixelFX.spawn(parent, "bonfire-eruption", dest + f_side * float(sgn_b), {
						"scale": Vector2(0.46, 0.46),
						"speed_scale": 1.9,
						"loop": false,
						"z_index": 5,
					})
			var bonfire_spr: AnimatedSprite2D = PixelFX.spawn(parent, "arcane-bonfire", dest, {
				"scale": Vector2(0.76, 0.76),
				"loop": true,
				"z_index": 5,
			})
			if bonfire_spr != null:
				var tw_b: Tween = bonfire_spr.create_tween()
				tw_b.tween_interval(3.45)
				tw_b.tween_property(bonfire_spr, "modulate:a", 0.0, 0.35)
				tw_b.parallel().tween_property(bonfire_spr, "scale", Vector2(0.45, 0.32), 0.35)
				tw_b.tween_callback(bonfire_spr.queue_free)
			PixelFX.spawn(parent, "wild-arcane-circle", dest, {
				"scale": Vector2(0.705, 0.526),
				"loop": false,
				"speed_scale": 1.5,
				"z_index": 4,
			})
		"galvanic_touch":
			if combo_index == 0:
				PixelFX.spawn(parent, "galvanic-chain", origin, {
					"rotation": facing,
					"pivot_override": Vector2(18.0, 48.0),
					"flip_v": cos(facing) < 0.0,
					"loop": false,
					"scale": Vector2(0.96, 0.90),
					"speed_scale": 1.85,
					"z_index": 7,
				})
				PixelFX.spawn(parent, "zap-hit", origin + f_dir * 42.0, {
					"loop": false,
					"scale": Vector2(0.88, 0.88),
					"speed_scale": 1.75,
					"z_index": 7,
				})
				LightUtil.flash_light(parent, origin + f_dir * 36.0, COL_WILD_CYAN, 0.65, 1.1, 0.12)
			elif combo_index == 1:
				for off_ang in [-0.11, 0.11]:
					PixelFX.spawn(parent, "galvanic-chain", origin, {
						"rotation": facing + off_ang,
						"pivot_override": Vector2(18.0, 48.0),
						"flip_v": cos(facing) < 0.0,
						"loop": false,
						"scale": Vector2(1.04, 0.94),
						"speed_scale": 1.9,
						"z_index": 7,
					})
				PixelFX.spawn(parent, "zap-hit", origin + f_dir * 48.0, {
					"loop": false,
					"scale": Vector2(1.02, 1.02),
					"speed_scale": 1.75,
					"z_index": 7,
				})
				LightUtil.flash_light(parent, origin + f_dir * 42.0, COL_WILD_CYAN, 0.78, 1.25, 0.13)
			else:
				PixelFX.spawn(parent, "galvanic-burst", origin + f_dir * 48.0, {
					"loop": false,
					"scale": Vector2(0.86, 0.86),
					"speed_scale": 1.65,
					"z_index": 7,
				})
				PixelFX.spawn(parent, "galvanic-chain", origin, {
					"rotation": facing,
					"pivot_override": Vector2(18.0, 48.0),
					"flip_v": cos(facing) < 0.0,
					"loop": false,
					"scale": Vector2(1.16, 1.06),
					"speed_scale": 1.8,
					"z_index": 7,
				})
				BurstFX.spawn(parent, origin + f_dir * 62.0, COL_WILD_CYAN, 78.0, 12, true, 0.26, "hit-spark")
				LightUtil.flash_light(parent, origin + f_dir * 48.0, COL_WILD_CYAN, 0.95, 1.45, 0.16)
		"chill_touch":
			if combo_index >= 2:
				PixelFX.spawn(parent, "chill-reap", origin + f_dir * 34.0, {
					"scale": Vector2(1.16, 1.16),
					"flip_h": cos(facing) < 0.0,
					"loop": false,
					"speed_scale": 1.55,
					"z_index": 7,
				})
				PixelFX.spawn(parent, "chill-touch-impact", origin + f_dir * 52.0, {
					"scale": Vector2(0.58, 0.58),
					"speed_scale": 1.7,
					"loop": false,
					"z_index": 7,
				})
				BurstFX.spawn(parent, origin + f_dir * 56.0, COL_CHILL, 64.0, 12, true, 0.28, "frost-bloom")
			else:
				PixelFX.spawn(parent, "chill-claw-slash", origin + f_dir * 28.0, {
					"rotation": facing,
					"flip_v": (cos(facing) < 0.0) != (combo_index == 1),
					"loop": false,
					"scale": Vector2(1.28, 1.20),
					"speed_scale": 1.65,
					"z_index": 7,
				})
				if combo_index == 1:
					PixelFX.spawn(parent, "chill-touch-impact", origin + f_dir * 52.0, {
						"scale": Vector2(0.42, 0.42),
						"speed_scale": 1.9,
						"loop": false,
						"z_index": 7,
					})
		_:
			BurstFX.spawn(parent, origin, COL_WILD_VIOLET, 34.0, 8, true, 0.22)


static func spawn_wild_surge(parent: Node, outcome_id: String, pos: Vector2, facing: float = 0.0, opts: Dictionary = {}) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	match outcome_id:
		"meteor_swarm":
			var target: Vector2 = opts.get("target_pos", pos + Vector2.from_angle(facing) * 180.0)
			PixelFX.spawn(parent, "meteor-blast", target, {
				"scale": Vector2(0.788, 0.788),
				"speed_scale": 1.25,
				"z_index": 7,
			})
			BurstFX.spawn(parent, target, COL_FIRE, 110.0, 22, true, 0.45, "fire-ring")
		"prismatic_spray":
			PixelFX.spawn(parent, "wild-arcane-circle", pos, {
				"scale": Vector2(1.034, 0.771),
				"loop": false,
				"speed_scale": 1.4,
				"z_index": 4,
			})
			for i in range(7):
				var ang: float = facing + (float(i) - 3.0) * 0.22
				var col: Color = PRISMATIC_COLORS[i]
				PixelFX.spawn(parent, "prismatic-spray-beam", pos + Vector2(0, -22), {
					"rotation": ang,
					"pivot_override": Vector2(30.0, 50.0),
					"flip_v": cos(ang) < 0.0,
					"loop": false,
					"scale": Vector2(1.45, 0.96 if i % 2 == 0 else 0.78),
					"modulate": Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.92),
					"speed_scale": 2.2,
					"z_index": 7,
				})
		"spontaneous_ignition":
			PixelFX.spawn(parent, "wild-ignition", pos + Vector2(0, -18), {
				"scale": Vector2(0.709, 0.709),
				"speed_scale": 1.25,
				"z_index": 7,
			})
			BurstFX.spawn(parent, pos, COL_FIRE, 145.0, 28, true, 0.46, "fire-ring")
		"grease_and_missiles":
			var slick: Node2D = spawn_grease_puddle(parent, pos, float(opts.get("radius", 120.0)), float(opts.get("duration", 8.0)))
			if slick != null and opts.has("on_ignited"):
				slick.set_meta("on_ignited", opts["on_ignited"])
		"polymorph_dwarf":
			PixelFX.spawn(parent, "polymorph-poof", pos + Vector2(0, -26), {
				"scale": Vector2(0.438, 0.438),
				"speed_scale": 1.15,
				"z_index": 8,
			})
			PixelFX.spawn(parent, "wild-arcane-circle", pos, {
				"scale": Vector2(0.987, 0.733),
				"loop": false,
				"speed_scale": 1.4,
				"z_index": 5,
			})
			BurstFX.spawn(parent, pos + Vector2(0, -24), COL_WILD_LIGHT, 92.0, 20, true, 0.42)


static func spawn_grease_puddle(parent: Node, pos: Vector2, radius: float = 120.0, duration: float = 8.0) -> Node2D:
	if parent == null or not is_instance_valid(parent):
		return null
	var root := Node2D.new()
	root.position = pos
	root.z_index = 1

	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var segs: int = 24
	for i in range(segs):
		var a: float = float(i) * TAU / float(segs)
		pts.append(Vector2(cos(a) * radius, sin(a) * radius * 0.72))
		uvs.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
	poly.polygon = pts
	poly.uv = uvs
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_GREASE
	poly.material = mat
	root.add_child(poly)

	var pfx: AnimatedSprite2D = PixelFX.spawn(root, "arcane-grease", Vector2.ZERO, {
		"scale": Vector2(radius / 40.5, radius / 40.5),
		"loop": true,
		"additive": false,
		"modulate": Color(1.0, 1.0, 1.0, 0.85),
		"z_index": 2,
	})
	parent.add_child(root)

	var tw: Tween = root.create_tween()
	tw.tween_interval(maxf(0.2, duration - 0.6))
	tw.tween_method(func(v: float):
		if is_instance_valid(mat):
			mat.set_shader_parameter("fade_alpha", v)
		if is_instance_valid(pfx):
			pfx.modulate.a = v * 0.85
	, 1.0, 0.0, 0.6)
	tw.tween_callback(root.queue_free)
	return root


static func make_mirror_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_MIRROR
	return mat
