# scripts/vfx/konan_vfx.gd
# VFX da Konan. Todo corpo de efeito é folha `pixelfx` na rampa da ficha
# (tools/build_konan_pixelfx.py): aço nas lâminas, carvão na fumaça e carmesim
# só onde há crítico garantido ou ultimate. Um efeito-herói por habilidade.
class_name KonanVFX
extends RefCounted

const COL_STEEL := Color(0.80, 0.84, 0.90)
const COL_SHADOW := Color(0.35, 0.39, 0.46)
const COL_CRIMSON := Color(0.79, 0.36, 0.40)   # #C95B66

const SLASH_PIVOT := Vector2(54, 62)
const FLURRY_PIVOT := Vector2(44, 62)
# A biblioteca ancora estes efeitos no boneco de demonstração; aqui o centro é o do desenho.
const X_PIVOT := Vector2(81, 65)
const SMOKE_PIVOT := Vector2(112, 156)
const STEP_PIVOT := Vector2(54, 46)


# Corte das adagas: arco de aço, tingido pela infusão quando houver.
static func slash(world: Node, pos: Vector2, facing: float, reach: float, upward: bool, tint: Color = COL_STEEL) -> void:
	var left: bool = cos(facing) < 0.0
	var sc: float = clampf(reach / 72.0, 1.1, 1.6)
	PixelFX.spawn(world, "konan-slash", pos, {
		"pivot_override": SLASH_PIVOT,
		"rotation": facing,
		"flip_v": left != upward,
		"scale": Vector2(sc, sc),
		"modulate": _tint(tint, 1.35),
		"speed_scale": 1.9,
		"z_index": 6,
	})


static func flurry(world: Node, pos: Vector2, facing: float, reach: float, tint: Color = COL_STEEL) -> void:
	var sc: float = clampf(reach / 66.0, 1.15, 1.7)
	PixelFX.spawn(world, "konan-flurry", pos, {
		"pivot_override": FLURRY_PIVOT,
		"rotation": facing,
		"flip_v": cos(facing) < 0.0,
		"scale": Vector2(sc, sc),
		"modulate": _tint(tint, 1.35),
		"speed_scale": 2.0,
		"z_index": 6,
	})


# Oportunista: o estouro carmesim nasce no ALVO, nunca na Konan.
static func opportunist_hit(world: Node, target_pos: Vector2, heavy: bool) -> void:
	var sc: float = 0.95 if heavy else 0.62
	PixelFX.spawn(world, "konan-backstab", target_pos + Vector2(0, -30), {
		"scale": Vector2(sc, sc), "modulate": Color(1.35, 1.25, 1.25, 1.0), "speed_scale": 1.7, "z_index": 8,
	})
	if heavy:
		LightUtil.flash_light(world, target_pos + Vector2(0, -30), COL_CRIMSON, 0.8, 1.1, 0.14)


static func shadow_step(world: Node, pos: Vector2, dir: Vector2) -> void:
	# Gira com a direção do avanço; à esquerda espelha para a fumaça continuar subindo
	PixelFX.spawn(world, "konan-shadow-step", pos + Vector2(0, -34), {
		"pivot_override": STEP_PIVOT,
		"rotation": dir.angle(),
		"flip_v": dir.x < -0.01,
		"scale": Vector2(2.0, 2.1),
		"modulate": Color(1.2, 1.2, 1.3, 0.92),
		"additive": false,
		"speed_scale": 1.5,
		"z_index": 5,
	})


static func smoke_bomb(world: Node, pos: Vector2, radius: float) -> void:
	# O cogumelo de fumaça cobre ~62 px para cada lado na escala 1
	var sc: float = clampf(radius / 74.0, 1.7, 2.7)
	PixelFX.spawn(world, "konan-smoke-bomb", pos + Vector2(0, 8), {
		"pivot_override": SMOKE_PIVOT,
		"scale": Vector2(sc, sc * 0.86),
		"modulate": Color(0.80, 0.82, 0.90, 0.56),
		"additive": false,
		"speed_scale": 1.75,
		"z_index": 7,
	}).set_frame_and_progress(SMOKE_POP_FRAME, 0.0)


# A esfera caindo já está desenhada no corpo: o efeito começa no estouro.
const SMOKE_POP_FRAME: int = 21


static func x_strike(world: Node, pos: Vector2, step: int, reach: float) -> void:
	var sc: float = reach / 64.0
	PixelFX.spawn(world, "konan-x-strike", pos, {
		"pivot_override": X_PIVOT,
		"flip_h": step % 2 == 1,
		"scale": Vector2(sc, sc),
		# Sem soma de luz: sobre o piso azul da cripta o carmesim aditivo vira rosa
		"modulate": Color(1.12, 0.74, 0.74, 1.0),
		"additive": false,
		"speed_scale": 1.9,
		"z_index": 8,
	})
	LightUtil.flash_light(world, pos, COL_CRIMSON, 1.0, 1.5, 0.16)


static func x_finale(world: Node, pos: Vector2) -> void:
	PixelFX.spawn(world, "konan-x-finale", pos + Vector2(0, 16), {
		"scale": Vector2(1.7, 1.55),
		"modulate": Color(1.12, 0.74, 0.74, 0.95),
		"additive": false,
		"speed_scale": 2.0,
		"z_index": -1,  # a esfera abre atrás dela: a pose final precisa ser lida
	})
	LightUtil.flash_light(world, pos + Vector2(0, -24), COL_CRIMSON, 1.5, 2.2, 0.26)


static func _tint(c: Color, gain: float) -> Color:
	var t: Color = c.lerp(Color.WHITE, 0.45)
	return Color(t.r * gain, t.g * gain, t.b * gain, 1.0)
