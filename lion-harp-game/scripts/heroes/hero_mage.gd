# scripts/heroes/hero_mage.gd
# Edwin — Mago de Magia Selvagem (Herói #02, GDD v3.0 §5.2 & heroi_02_edwin.md):
#   8 Magias   Dardo de Chamas, Míssil Arcano, Orbe Cromático, Raio Glacial,
#              Cone de Brasas, Fogueira Arcana, Toque Galvânico e Toque Gelado
#   Dash       Blink Arcano             — Espaço; teleporte instantâneo seguro com i-frames (escala INT)
#   Passiva    Fluxo Arcano             — magias geram Acúmulos de Mana; ao teto, dobra a próxima Ativa
#   Ativa      Onda de Choque             — Q / botão direito; explosão circular + repulsão (WIS/INT)
#   Ultimate   Surto de Magia Selvagem  — R; roleta ponderada de 5 resultados (incl. Polimorfia Anão 3%)
class_name HeroMage
extends HeroBase

signal form_changed(is_dwarf: bool)

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const SPRITE_SCALE: float = EdwinAnimData.SPRITE_SCALE

const BLINK_BASE_DIST: float = 225.0
const BLINK_COOLDOWNS: Array = [1.1, 0.85, 0.65]
const BLINK_IFRAMES: float = 0.28
const SWITCH_COOLDOWN: float = 0.08
const ACTIVE_COOLDOWNS: Array = [5.5, 4.2, 3.2]
const ACTIVE_TIME: float = 0.24
const INPUT_BUFFER_SEC: float = 0.10
const ULT_DURATION: float = 5.0
const ULT_METEOR_INTERVAL: float = 0.48
const ULT_CHARGE_PER_STACK: float = 4.0
const ULT_CHARGE_PER_KILL: float = 2.0
const DWARF_HURTBOX_MULT: float = 0.72
const DWARF_EVADE_FRAC: float = 0.28
const MIRROR_DURATION: float = 8.0
const GREASE_RADIUS: float = 120.0
const GREASE_DURATION: float = 8.0

# Pesos oficiais da Roleta de Surto (base 300 antes de Anão 1×, base 291 após Anão)
# Arquétipo de entrega de cada magia — define se ela é de CONTATO (corpo a corpo),
# PROJÉTIL, FEIXE instantâneo ou ZONA. Antes `chill_touch` ("Toque") disparava um
# projétil a 580 px/s e `glacial_ray` ("Raio") era um projétil lento em vez de feixe.
const SPELL_DELIVERY: Dictionary = {
	"flame_dart": "projectile",
	"arcane_missile": "projectile",
	"chromatic_orb": "projectile",
	"glacial_ray": "beam",
	"ember_cone": "contact",
	"arcane_bonfire": "zone",
	"galvanic_touch": "contact",
	"chill_touch": "contact",
}
const CAST_TRACK_RATE: float = 7.5   # rad/s de correção de mira durante o windup

# DECISÃO DO AUTOR (09/12/2026): transformação de sprite NÃO substitui quadro desenhado.
# A versão anterior deslocava/girava/inclinava o PNG inteiro durante a conjuração e o
# resultado foi "um asset parado balançando na tela", desconfortável de ver. O corpo
# agora só ACOMPANHA o golpe, de forma sutil e curta; a fluidez de verdade virá dos
# quadros de coil e follow-through (ver AGENT_SYNC.md — PixelLab / Antigravity).
#   lean — inclinação mínima, só para o gesto não sair de um tronco rígido
#   sway — mantém capa e cabelo vivos durante a ação (sem isso o corpo congela)
const CAST_ACT: Dictionary = {
	"contact":    {"lean": 0.045, "sway": 2.2},
	"projectile": {"lean": 0.030, "sway": 1.8},
	"beam":       {"lean": 0.025, "sway": 1.6},
	"zone":       {"lean": 0.020, "sway": 2.0},
}

const SURGE_WEIGHTS: Array = [
	{"id": "meteor_swarm", "weight": 79},
	{"id": "prismatic_spray", "weight": 79},
	{"id": "spontaneous_ignition", "weight": 75},
	{"id": "grease_and_missiles", "weight": 58},
	{"id": "polymorph_dwarf", "weight": 9},
]

var dash_cd: float = 0.0
var active_cd: float = 0.0
var mana_stacks: int = 0
var is_dwarf: bool = false
var dwarf_polymorph_used: bool = false
var last_surge_id: String = ""

var _switch_cd: float = 0.0
var _buf_attack_t: float = 0.0
var _buf_dash_t: float = 0.0
var _buf_active_t: float = 0.0
var _queued_switch_slot: int = -1
var _weave_boost_t: float = 0.0
var _ult_active: bool = false
var _ult_time: float = 0.0
var _meteor_t: float = 0.0
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _switch_flash: float = 0.0
var _blink_flash: float = 0.0
var _mirror_charges: int = 0
var _mirror_time: float = 0.0
var _mirror_angle: float = 0.0
var _mirror_sprites: Array[Sprite2D] = []
var _grease_puddles: Array[Dictionary] = []
var _grease_slow_t: float = 0.0
var _base_body_radius: float = 14.0
var _body_col_shape: CircleShape2D = null

var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_facing: float = 0.0
var _atk_anim_key: String = ""
var _last_beam_hits: int = 0
var _chained_cast: bool = false
var _last_finish_t: float = -10.0

var _tex_human: Texture2D
var _tex_dwarf: Texture2D
var _wild_aura: Dictionary = {}


func _ready() -> void:
	move_speed = 240.0
	_init_common_nodes(_base_body_radius)
	for ch in get_children():
		if ch is CollisionShape2D and (ch as CollisionShape2D).shape is CircleShape2D:
			_body_col_shape = (ch as CollisionShape2D).shape as CircleShape2D
			break
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.enemy_killed.connect(_on_enemy_killed)


func _build_nodes() -> void:
	_tex_human = load(SPRITE_DIR + "edwin.png")
	_tex_dwarf = load(SPRITE_DIR + "edwin_dwarf.png")
	_anim_profile = EdwinAnimData.build_anim_profile(false)
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	EdwinAnimData.populate_rig(_rig, _tex_human, _tex_dwarf)
	_wild_aura = EdwinVFX.create_wild_aura(_rig.body_pivot, false)
	_rig.step_triggered.connect(_on_step_triggered)
	_bind_rig_aliases()
	_sprite.play("idle_down")
	_rig.sync_frame_anchor()

	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _on_step_triggered(_step_index: int) -> void:
	if state != HeroState.MOVING:
		return
	if is_dwarf:
		# Passinhos apressados e pesados da Polimorfia Selvagem
		EdwinVFX.spawn_dwarf_step(get_parent(), global_position, velocity)
	else:
		EnvUtil.make_dust_burst(get_parent(), global_position, -velocity, _anim_profile.step_dust_color, 3)


func get_wild_aura() -> Dictionary:
	return _wild_aura


func get_mana_stack_cap() -> int:
	return 4 if int(RunData.kit_levels.get("passive", 1)) >= 2 else 5


func is_arcane_flow_ready() -> bool:
	return mana_stacks >= get_mana_stack_cap()


func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_ult_duration() -> float:
	return ULT_DURATION


func get_mirror_charges() -> int:
	return _mirror_charges if _mirror_time > 0.0 else 0


func get_hurtbox_radius() -> float:
	return _body_col_shape.radius if _body_col_shape != null else _base_body_radius


func get_dash_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var base: float = float(BLINK_COOLDOWNS[lv - 1])
	return maxf(0.32, base * maxf(0.55, 1.0 - float(RunData.get_attribute("INT")) * 0.018))


func get_active_cooldown_max() -> float:
	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	return float(ACTIVE_COOLDOWNS[lv - 1])


func reduce_skill_cooldowns(sec: float) -> void:
	dash_cd = maxf(0.0, dash_cd - sec)
	active_cd = maxf(0.0, active_cd - sec)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked or state == HeroState.DEAD:
		return
	if event.is_action_pressed("interact") and current_interactable != null and is_instance_valid(current_interactable):
		current_interactable.interact(self)
		get_viewport().set_input_as_handled()
		return
	if not combat_enabled:
		return
	if event.is_action_pressed("attack"):
		if not _try_attack():
			_buf_attack_t = INPUT_BUFFER_SEC
	elif event.is_action_pressed("dash"):
		if dash_cd > 0.0 or state == HeroState.SKILL:
			_buf_dash_t = INPUT_BUFFER_SEC
		else:
			_try_dash()
	elif event.is_action_pressed("active_skill"):
		if active_cd > 0.0 or state == HeroState.SKILL:
			_buf_active_t = INPUT_BUFFER_SEC
		else:
			_try_active()
	elif event.is_action_pressed("ultimate"):
		_try_ultimate()
	elif event.is_action_pressed("weapon_slot_1"):
		_try_switch(0)
	elif event.is_action_pressed("weapon_slot_2"):
		_try_switch(1)
	elif event.is_action_pressed("weapon_slot_3"):
		_try_switch(2)
	elif event.is_action_pressed("weapon_next"):
		_try_switch_cycle(1)
	elif event.is_action_pressed("weapon_prev"):
		_try_switch_cycle(-1)


func _physics_process(delta: float) -> void:
	if state == HeroState.DEAD:
		return
	_tick_timers(delta)
	_update_interactable()
	_update_aim()
	_update_camera(delta)

	if input_locked:
		velocity = Vector2.ZERO
		is_backpedaling = false
		_animate(delta)
		return

	if _buf_dash_t > 0.0 and dash_cd <= 0.0 and state != HeroState.SKILL:
		_buf_dash_t = 0.0
		_try_dash()
	if _buf_active_t > 0.0 and active_cd <= 0.0 and state != HeroState.SKILL:
		_buf_active_t = 0.0
		_try_active()

	if combat_enabled and (_buf_attack_t > 0.0 or Input.is_action_pressed("attack")):
		if state != HeroState.SKILL and (not _combo.is_attacking() or _combo.can_cancel()):
			if _try_attack():
				_buf_attack_t = 0.0
		elif _buf_attack_t > 0.0 and _combo.get_move_progress() >= 0.55:
			_try_attack()

	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if _skill_time > 0.0:
		var sk_spd: float = move_speed * RunData.get_move_speed_mult() * 0.58
		var sk_target: Vector2 = move_in.normalized() * sk_spd if move_in.length() > 0.1 else Vector2.ZERO
		_move_vel = _move_vel.lerp(sk_target, 1.0 - exp(-12.0 * delta))
		velocity = _move_vel
		is_backpedaling = false
	else:
		var spd: float = move_speed * get_sprint_mult() * RunData.get_move_speed_mult()
		is_backpedaling = combat_enabled and not is_sprinting and move_in.length() > 0.1 and move_in.normalized().dot(Vector2.from_angle(facing_angle)) < -0.25
		if is_backpedaling:
			spd *= BACKPEDAL_SPEED_MULT
		if state == HeroState.ATTACKING and _atk_move != null:
			# Fluidez inspirada em Wizard of Legend: passos ágeis durante a conjuração
			# (projéteis quase soltos; contato ancora leve p/ step-in de 4.0x ter precisão).
			var deliv_m: String = String(SPELL_DELIVERY.get(_resolve_spell_id(_atk_move, _atk_weapon), "projectile"))
			var prog_m: float = _combo.get_move_progress()
			if deliv_m == "projectile":
				if _atk_index >= 2:
					spd *= lerpf(0.66, 0.92, clampf((prog_m - 0.45) / 0.55, 0.0, 1.0))
				else:
					spd *= lerpf(0.88, 0.96, clampf((prog_m - 0.35) / 0.65, 0.0, 1.0))
			elif deliv_m == "contact":
				spd *= lerpf(0.38, 0.84, clampf((prog_m - 0.35) / 0.65, 0.0, 1.0))
			else:
				spd *= lerpf(0.64, 0.90, clampf((prog_m - 0.45) / 0.55, 0.0, 1.0))
		var target_vel: Vector2 = move_in.normalized() * spd if move_in.length() > 0.1 else Vector2.ZERO
		var accel: float = 28.0 if target_vel.length_squared() > 0.0 else 20.0
		_move_vel = _move_vel.lerp(target_vel, 1.0 - exp(-accel * delta))
		_impulse = _impulse.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))
		velocity = _move_vel + _impulse
		if state != HeroState.ATTACKING and state != HeroState.SKILL:
			state = HeroState.MOVING if _move_vel.length() > 14.0 else HeroState.IDLE
	move_and_slide()
	_animate(delta)


func _process(delta: float) -> void:
	if _rig != null and state != HeroState.DEAD:
		_rig.sync_frame_anchor()
	_update_mirrors(delta)
	_tick_grease_puddles(delta)
	if not combat_enabled or state == HeroState.DEAD:
		return
	var regen: float = RunData.get_regen_per_second()
	if regen > 0.0 and RunData.hp < RunData.max_hp:
		heal(regen * delta, false)


func _tick_timers(delta: float) -> void:
	_update_sprint(delta)
	_iframes = maxf(0.0, _iframes - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_buf_attack_t = maxf(0.0, _buf_attack_t - delta)
	_buf_dash_t = maxf(0.0, _buf_dash_t - delta)
	_buf_active_t = maxf(0.0, _buf_active_t - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_weave_boost_t = maxf(0.0, _weave_boost_t - delta)
	_switch_flash = maxf(0.0, _switch_flash - delta)
	_blink_flash = maxf(0.0, _blink_flash - delta)
	_track_cast_aim(delta)
	if _skill_time > 0.0:
		_skill_time -= delta
		if _skill_time <= 0.0:
			state = HeroState.IDLE
	if _mirror_time > 0.0:
		_mirror_time -= delta
		if _mirror_time <= 0.0:
			_clear_mirrors()
	if _ult_active:
		_ult_time -= delta
		_meteor_t -= delta
		if _meteor_t <= 0.0:
			_meteor_t = ULT_METEOR_INTERVAL
			_spawn_meteor_strike()
		if _ult_time <= 0.0:
			_end_ultimate()


# Mira "viva": durante o windup a conjuração ainda corrige o ângulo em direção ao
# cursor, para o golpe sair onde o jogador está olhando (antes travava no frame 0).
func _track_cast_aim(delta: float) -> void:
	if _atk_move == null or not combat_enabled or _combo == null:
		return
	if _combo.get_move_progress() >= _combo.get_hit_frac():
		return
	var diff: float = wrapf(facing_angle - _atk_facing, -PI, PI)
	_atk_facing += clampf(diff, -CAST_TRACK_RATE * delta, CAST_TRACK_RATE * delta)


# Acompanhamento sutil do corpo na conjuração. Devolve [lean, sway] — sem deslocamento
# de raiz e sem torção: era isso que fazia o sprite "balançar parado".
func _cast_act_pose() -> Array:
	var delivery: String = String(SPELL_DELIVERY.get(_resolve_spell_id(_atk_move, _atk_weapon), "projectile"))
	var a: Dictionary = CAST_ACT.get(delivery, CAST_ACT["projectile"])
	var p: float = _combo.get_move_progress()
	var h: float = _combo.get_hit_frac()
	var sgn: float = signf(cos(_atk_facing))
	if absf(sgn) < 0.01:
		sgn = 1.0
	# sobe até o acerto e decai logo depois — nada de oscilação prolongada
	var amp: float = (p / maxf(h, 0.01)) if p < h else exp(-((p - h) / maxf(1.0 - h, 0.01)) * 5.0)
	return [sgn * float(a["lean"]) * clampf(amp, 0.0, 1.0), float(a["sway"])]


func _animate(delta: float) -> void:
	if state == HeroState.DEAD or _rig == null:
		return
	var is_atk: bool = _atk_move != null
	var is_skill: bool = state == HeroState.SKILL
	var moving: bool = state == HeroState.MOVING
	var pfx: String = "dwarf_" if is_dwarf else ""

	if is_atk:
		_update_direction_25d(Vector2.from_angle(_atk_facing), true, true)
	elif is_skill:
		_update_direction_25d(_skill_dir, true, true)
	elif combat_enabled:
		_update_direction_25d(_loco_facing_vec(), true, false)
	elif moving:
		_update_direction_25d(velocity, false, false)

	var action_active: bool = is_atk or is_skill
	_rig.check_locomotion_transition(moving, action_active)
	_rig.check_turn_pop(action_active)

	var profile_key: String = _resolve_move_profile_key()
	var m_cfg: Dictionary = _anim_profile.move_profiles.get(profile_key, {})
	if is_atk:
		var act: Array = _cast_act_pose()
		_atk_anim_key = EdwinAnimData.attack_anim_for_move(is_dwarf, _atk_move, _resolve_spell_id(_atk_move, _atk_weapon), _atk_index, _facing_dir)
		_rig.set_action_pose(_atk_anim_key, _combo.get_move_progress(), _combo.get_hit_frac(), m_cfg,
			act[0], 0.0, _action_flip_override(), 0.0, 0.0, act[1], _chained_cast)
	elif is_skill:
		_rig.set_action_pose(EdwinAnimData.skill_anim_for_active(is_dwarf, _facing_dir), 1.0 - _skill_time / ACTIVE_TIME, 0.3, m_cfg,
			0.0, 0.0, -1, 0.0, 0.0, 2.4)
	else:
		var loco_anim: String = pfx + _loco_verb(moving) + _facing_dir
		var spd_ratio: float = clampf(velocity.length() / _loco_ref_speed(), 0.75, 1.45)
		_rig.set_locomotion(loco_anim, spd_ratio, moving, is_backpedaling, velocity, move_speed, 1.15 if is_dwarf else 1.0, -1)

	var tint := Color.WHITE
	if _blink_flash > 0.0:
		tint = Color(0.85, 0.75, 1.45, 0.92)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		tint = Color(1, 1, 1, 0.55)

	var outline_w: float = 0.0
	var outline_col := EdwinVFX.COL_WILD_VIOLET
	var rim_col := Color(0.608, 0.427, 1.0, 0.0)
	var pulse_t: float = Time.get_ticks_msec() * 0.001
	if _ult_active:
		outline_w = 1.5
		outline_col = Color(1.0, 0.50, 0.24, 0.95)
		rim_col = Color(1.0, 0.54, 0.25, 0.36 + 0.14 * sin(pulse_t * 10.0))
	elif combat_enabled and is_arcane_flow_ready():
		outline_w = 1.35
		outline_col = EdwinVFX.COL_WILD_LIGHT
		rim_col = Color(0.75, 0.56, 1.0, 0.36 + 0.14 * sin(pulse_t * 9.0))
	elif _switch_flash > 0.0:
		outline_w = 1.3
		outline_col = EdwinVFX.COL_WILD_CYAN
		rim_col = Color(0.55, 0.85, 1.0, 0.45)

	var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
	_rig.tick(delta, moving, action_active, Vector2.ONE, tint, outline_w, outline_col, rim_col, flashes_on, 1.25 if _ult_active else 1.0)

	# Aura de Magia Selvagem: intensidade = Acúmulos de Mana; caos = Surto / Forma Anão
	var charge_ratio: float = float(mana_stacks) / maxf(float(get_mana_stack_cap()), 1.0) if combat_enabled else 0.0
	var chaos_target: float = 0.0
	if _ult_active:
		chaos_target = 1.0
	elif is_dwarf:
		chaos_target = 0.30
	EdwinVFX.update_wild_aura(_wild_aura, delta, charge_ratio, combat_enabled and is_arcane_flow_ready(), chaos_target, velocity)

	if combat_enabled or _ult_active or get_mirror_charges() > 0:
		queue_redraw()


func _action_flip_override() -> int:
	if not is_dwarf and _atk_move != null and _facing_dir in ["down", "up"] and _atk_move.body_animation in ["cast_jab", "cast_sweep", "cast_palm", "cast_claw", "cast_throw", "cast_channel"] and (_atk_index % 2 == 1) and absf(cos(_atk_facing)) < 0.35:
		return 0 if _facing_left else 1
	return -1


func _resolve_move_profile_key() -> String:
	if is_dwarf:
		return "dwarf_cast"
	if _atk_move != null:
		var body: String = _atk_move.body_animation
		if EdwinAnimData.MOVE_PROFILES.has(body):
			return body
	return "cast_jab"


func _draw() -> void:
	if is_backpedaling and state != HeroState.DEAD and combat_enabled:
		var back_dir: Vector2 = -Vector2.from_angle(facing_angle)
		var back_side: Vector2 = back_dir.orthogonal()
		var back_base: Vector2 = Vector2(0, 4) + back_dir * 20.0
		draw_line(back_base - back_dir * 7.0 + back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
		draw_line(back_base - back_dir * 7.0 - back_side * 8.0, back_base + back_dir * 7.0, Color(1.0, 0.65, 0.3, 0.72), 2.5)
	if combat_enabled and state != HeroState.DEAD:
		var w_draw: WeaponData = _atk_weapon if _atk_weapon != null else RunData.get_active_weapon()
		var sp_draw: String = _resolve_spell_id(_atk_move, w_draw) if w_draw != null else "flame_dart"
		var deliv_draw: String = String(SPELL_DELIVERY.get(sp_draw, "projectile"))
		var inf_draw: Dictionary = RunData.get_infusion(RunData.active_slot)
		var inf_el_draw: String = String(inf_draw.get("element", ""))
		var base_col: Color = RunData.ELEMENT_COLORS.get(inf_el_draw, w_draw.accent_color if w_draw != null else EdwinVFX.COL_WILD_VIOLET)
		var aim_col: Color = Color(1.0, 0.54, 0.24, 0.58) if _ult_active else (Color(1.0, 0.65, 0.3, 0.56) if is_backpedaling else Color(base_col.r, base_col.g, base_col.b, 0.38))
		var ang: float = _atk_facing if _atk_move != null else facing_angle
		var dir_v: Vector2 = Vector2.from_angle(ang)
		var side_v: Vector2 = dir_v.orthogonal()
		var arc_half: float = 0.58 if deliv_draw == "contact" else 0.38
		var arc_r: float = 22.0 if is_dwarf else 28.0
		var tip_len: float = 31.0 if is_dwarf else 37.0
		draw_set_transform(Vector2(0.0, 4.0), 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, arc_r, ang - arc_half, ang + arc_half, 16, aim_col, 2.2)
		var pts := PackedVector2Array([dir_v * tip_len, dir_v * arc_r + side_v * 5.8, dir_v * arc_r - side_v * 5.8])
		draw_colored_polygon(pts, aim_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _ult_active:
		draw_arc(Vector2.ZERO, 30.0, 0.0, TAU, 28, Color(1.0, 0.52, 0.22, 0.30), 2.0)


# ─── Hurtbox do Anão (-28%) & Reflexos Ilusórios ──────────────────────────────
func take_damage(amount: int, source: Node = null) -> void:
	if state == HeroState.DEAD or not combat_enabled or is_invulnerable():
		return
	if get_mirror_charges() > 0:
		_consume_mirror_image()
		return
	if is_dwarf and randf() < DWARF_EVADE_FRAC:
		_iframes = maxf(_iframes, 0.16)
		if _rig != null:
			_rig.impulse_squash(Vector2(1.10, 0.90))
		if get_parent() != null:
			FloatText.spawn(get_parent(), global_position + Vector2(0, -88), "BAIXINHO!", EdwinVFX.COL_WILD_LIGHT, 16)
		return
	super.take_damage(amount, source)


# ─── Conjuração & 8 Magias Arcanas ───────────────────────────────────────────
func _try_attack() -> bool:
	if state == HeroState.SKILL:
		return false
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null or weapon.combo_moves.is_empty():
		return false
	var raw_spd: float = 1.0 + (RunData.get_attack_speed_mult() - 1.0) * 0.65
	var spd_mult: float = raw_spd * (1.08 if _weave_boost_t > 0.0 else 1.0)
	var ok: bool = _combo.request_attack(weapon, spd_mult)
	if ok:
		_weave_boost_t = 0.0
	return ok


func _on_move_started(move: ComboMove, weapon: WeaponData, index: int, _duration: float) -> void:
	_atk_move = move
	_atk_weapon = weapon
	_atk_slot = RunData.active_slot
	_atk_index = index
	_atk_facing = facing_angle
	_update_direction_25d(Vector2.from_angle(_atk_facing), true, true)
	_atk_anim_key = EdwinAnimData.attack_anim_for_move(is_dwarf, move, _resolve_spell_id(move, weapon), index, _facing_dir)
	state = HeroState.ATTACKING
	var pk: String = _resolve_move_profile_key()
	var m_cfg_s: Dictionary = _anim_profile.move_profiles.get(pk, {})
	if move.movement_impulse.length_squared() > 0.0:
		var aim_dir: Vector2 = Vector2.from_angle(_atk_facing)
		var deliv_s: String = String(SPELL_DELIVERY.get(_resolve_spell_id(move, weapon), "projectile"))
		var step_mult: float = 4.0 if deliv_s == "contact" else 3.6
		var imp_x: float = minf(move.movement_impulse.x, 0.0) if is_backpedaling else (move.movement_impulse.x * step_mult)
		if deliv_s == "contact":
			_impulse = aim_dir * imp_x
		else:
			_impulse += aim_dir * imp_x
	var now_s: float = Time.get_ticks_msec() * 0.001
	_chained_cast = (index >= 1) and ((now_s - _last_finish_t) <= 0.22)
	if _rig != null:
		_rig.impulse_squash(m_cfg_s.get("squash_windup", Vector2(0.95, 1.05)))
		_rig.impulse_recoil(-Vector2.from_angle(_atk_facing) * absf(float(m_cfg_s.get("recoil_windup", 2.5))))
		_rig.set_action_pose(_atk_anim_key, 0.0, _combo.get_hit_frac(), m_cfg_s, 0.0, 0.0, _action_flip_override(), 0.0, 0.0, 0.0, _chained_cast)
	# Carga visível só onde há preparação de verdade (estocada / impacto de solo)
	if (pk == "cast_lunge" or pk == "cast_slam") and get_parent() != null and _rig != null:
		var charge_f: int = maxi(1, EdwinAnimData.get_impact_frame(_atk_anim_key) - 1)
		var hand: Vector2 = _rig.to_global(_rig.get_weapon_tip_local(_atk_anim_key, charge_f, ATTACK_ORIGIN))
		EdwinVFX.spawn_charge(get_parent(), hand, EdwinVFX.COL_WILD_VIOLET, _duration * _combo.get_hit_frac())
	match pk:
		"cast_jab", "cast_throw", "cast_channel":
			AudioManager.play("swing", 0.36, 0.14)
		"cast_sweep", "cast_palm", "cast_claw":
			AudioManager.play("swing", 0.44, 0.12)
		"cast_lunge":
			AudioManager.play("swing_heavy", 0.42, 0.10)
		"cast_slam":
			AudioManager.play("swing_heavy", 0.48, 0.08)
		_:
			AudioManager.play("swing", 0.35, 0.16)


func _on_move_hit(move: ComboMove, weapon: WeaponData, index: int) -> void:
	if _atk_move != move:
		return
	var world: Node = get_parent()
	if world == null:
		return
	var damage: float = Combat.base_weapon_damage(weapon, move.damage_multiplier) * RunData.get_elemental_damage_mult() * 0.85
	var is_crit: bool = randf() < RunData.get_crit_chance()
	if is_crit:
		damage *= 2.0
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var spell_id: String = _resolve_spell_id(move, weapon)
	var atk_anim: String = _atk_anim_key if _atk_anim_key != "" else EdwinAnimData.attack_anim_for_move(is_dwarf, move, spell_id, index, _facing_dir)
	var impact_f: int = EdwinAnimData.get_impact_frame(atk_anim)
	if _rig != null and _rig.sprite != null:
		var fov: int = _action_flip_override()
		if fov >= 0:
			_rig.sprite.flip_h = (fov == 1)
	var hand_tip: Vector2 = _rig.to_global(_rig.get_weapon_tip_local(atk_anim, impact_f, ATTACK_ORIGIN + dir * 24.0)) if _rig != null else (global_position + ATTACK_ORIGIN + dir * 24.0)
	var origin: Vector2 = hand_tip if hand_tip.distance_to(global_position) > 4.0 else (global_position + ATTACK_ORIGIN + dir * 24.0)
	var inf: Dictionary = RunData.get_infusion(_atk_slot)
	var inf_el: String = String(inf.get("element", ""))
	var col: Color = RunData.ELEMENT_COLORS.get(inf_el, weapon.accent_color)
	var focus_col: Color = col if inf_el != "" else EdwinVFX.COL_WILD_VIOLET
	var target_pos: Vector2 = origin + dir * minf(weapon.reach, 190.0)
	var hits_n: int = 0

	match spell_id:
		"flame_dart":
			if index == 0:
				HeroProjectile.spawn(world, origin, dir, 590.0, damage, _atk_slot, self, {
					"crit": is_crit, "color": col, "knockback": weapon.knockback,
					"radius": 12.0, "body_scale": 0.62, "life": 0.96, "effect": "burn", "spell_id": spell_id,
				})
			elif index == 1:
				HeroProjectile.spawn(world, origin, dir, 610.0, damage * 1.08, _atk_slot, self, {
					"crit": is_crit, "color": col, "knockback": weapon.knockback,
					"radius": 13.0, "body_scale": 0.68, "pierce": 1, "life": 0.96, "effect": "burn", "spell_id": spell_id,
				})
			else:
				HeroProjectile.spawn(world, origin, dir, 560.0, damage * 1.22, _atk_slot, self, {
					"crit": is_crit, "color": col, "knockback": weapon.knockback,
					"radius": 14.5, "body_scale": 0.80, "pierce": 1, "aoe_radius": 56.0, "life": 1.0, "effect": "burn", "spell_id": spell_id,
				})
			_try_ignite_grease_near(global_position + dir * 130.0, 145.0)
		"arcane_missile":
			var m_count: int = 2 if index == 0 else (3 if index == 1 else 5)
			var dmg_per_m: float = damage * (0.56 if m_count == 2 else (0.44 if m_count == 3 else 0.34))
			var spread_step: float = 0.42 if m_count < 5 else 0.32
			var m_orth: Vector2 = dir.orthogonal()
			for i in range(m_count):
				var centered_i: float = float(i) - float(m_count - 1) * 0.5
				var off_ang: float = centered_i * spread_step
				var off_lat: float = centered_i * 12.0
				HeroProjectile.spawn(world, origin + m_orth * off_lat, dir.rotated(off_ang), 575.0, dmg_per_m, _atk_slot, self, {
					"crit": is_crit, "homing": 13.0, "color": EdwinVFX.COL_WILD_VIOLET if inf_el == "" else col,
					"knockback": weapon.knockback * 0.7, "radius": 8.5, "life": 1.15, "spell_id": spell_id,
				})
		"chromatic_orb":
			var bonus_mult: float = 1.22 if inf_el != "" else 1.0
			var orb_col: Color = col
			var orb_eff: String = "burn" if inf_el == "fire" else ("chill" if inf_el == "ice" else "")
			if inf_el == "":
				if index == 0:
					orb_col = Color(1.0, 0.44, 0.22)
					orb_eff = "burn"
				elif index == 1:
					orb_col = EdwinVFX.COL_CHILL
					orb_eff = "chill"
				else:
					orb_col = EdwinVFX.COL_WILD_LIGHT
					orb_eff = "chill_vuln"
				focus_col = orb_col
			elif orb_eff == "" and index >= 2:
				orb_eff = ["burn", "chill", "chill_vuln"][randi() % 3]
			HeroProjectile.spawn(world, origin, dir, 455.0, damage * bonus_mult, _atk_slot, self, {
				"crit": is_crit, "aoe_radius": 84.0 if index < 2 else 124.0, "color": orb_col,
				"body_scale": 0.62 if index < 2 else 0.78,
				"knockback": weapon.knockback, "radius": 12.0, "life": 1.05,
				"effect": orb_eff, "spell_id": spell_id,
			})
			if inf_el == "fire" or inf_el == "plasma" or index == 0 or index >= 2:
				_try_ignite_grease_near(target_pos, 150.0)
		"glacial_ray":
			# Feixe instantâneo: "Raio" não é projétil — perfura até 4 (6 no finisher) e estilhaça alvos resfriados
			_last_beam_hits = 0
			target_pos = _hit_beam_spell(world, global_position, dir, damage, weapon.reach,
				40.0 if index >= 2 else 30.0, weapon.knockback, is_crit, 6 if index >= 2 else 4,
				EdwinVFX.COL_WILD_CYAN if inf_el == "" else col, origin)
			hits_n += _last_beam_hits
		"ember_cone":
			var ember_half: float = deg_to_rad(72.0) if index >= 2 else deg_to_rad(50.0)
			hits_n += _hit_cone_spell(world, origin, dir, damage, weapon.reach, ember_half, weapon.knockback, is_crit, "burn", col).size()
			if index >= 2:
				HazardZone.spawn(world, global_position + dir * 86.0, 58.0, 1.8, maxf(4.0, damage * 0.24), 0.45, Color(1.0, 0.46, 0.16), false)
			_try_ignite_grease_near(global_position + dir * 82.0, 125.0)
		"arcane_bonfire":
			var zone_pos: Vector2 = _pick_cast_point(dir, 175.0)
			var bf_rad: float = 92.0 if index >= 2 else 74.0
			target_pos = zone_pos
			hits_n += _erupt_bonfire_zone(world, zone_pos, bf_rad, damage * 0.60, is_crit)
			HazardZone.spawn(world, zone_pos, bf_rad, 3.8, maxf(5.0, damage * 0.42), 0.55, Color(1.0, 0.52, 0.20), false)
			if index >= 2:
				AudioManager.play_at("ground_slam", zone_pos, 0.48, 0.08)
			_try_ignite_grease_near(zone_pos, 115.0)
		"galvanic_touch":
			var galv_col: Color = EdwinVFX.COL_WILD_CYAN if inf_el == "" else col
			var galv_reach: float = weapon.reach + (18.0 if index >= 2 else 0.0)
			var galv_hits: Array[Node] = _hit_cone_spell(world, global_position, dir, damage, galv_reach, deg_to_rad(56.0), weapon.knockback, is_crit, "stun", galv_col)
			hits_n += galv_hits.size()
			if not galv_hits.is_empty():
				var arc_n: int = mini(3, galv_hits.size())
				for k in range(arc_n):
					if is_instance_valid(galv_hits[k]):
						LightningFX.spawn(world, origin, (galv_hits[k] as Node2D).global_position + Vector2(0, -24), galv_col)
			_arc_chain_lightning(world, galv_hits, damage * 0.55, 3 if index >= 2 else 1, 150.0, is_crit, galv_col)
		"chill_touch":
			# Toque = contato: garra gélida curta (varredura ampla no finisher) que puxa levemente alvos atingidos
			var chill_half: float = deg_to_rad(115.0) if index >= 2 else deg_to_rad(64.0)
			var chill_kb: float = -weapon.knockback * (1.35 if index >= 2 else 1.0)
			hits_n += _hit_cone_spell(world, origin, dir, damage, weapon.reach, chill_half, chill_kb, is_crit, "chill_vuln",
				EdwinVFX.COL_CHILL if inf_el == "" else col).size()
			target_pos = global_position + dir * weapon.reach * 0.65
		_:
			# Fallback legado (Cajado / Tomo / Orbe)
			match weapon.weapon_type:
				WeaponData.WeaponType.TOME:
					HeroProjectile.spawn(world, origin, dir, 460.0, damage, _atk_slot, self, {
						"crit": is_crit, "aoe_radius": 78.0 if index < 2 else 108.0, "color": col, "knockback": weapon.knockback, "radius": 12.0, "life": 1.0,
					})
				WeaponData.WeaponType.ORB:
					var count: int = 2 if index == 1 else (3 if index == 2 else 1)
					for i in range(count):
						var off_ang2: float = (float(i) - float(count - 1) * 0.5) * 0.22
						HeroProjectile.spawn(world, origin, dir.rotated(off_ang2), 620.0, damage * (0.75 if count > 1 else 1.0), _atk_slot, self, {
							"crit": is_crit, "pierce": 1 if index == 2 else 0, "color": col, "knockback": weapon.knockback, "radius": 9.0, "life": 0.95,
						})
				_:
					var count_s: int = 1 if index == 0 else (2 if index == 1 else 3)
					for i in range(count_s):
						var off_ang_s: float = (float(i) - float(count_s - 1) * 0.5) * 0.18
						HeroProjectile.spawn(world, origin, dir.rotated(off_ang_s), 560.0, damage * (0.85 if count_s > 1 else 1.0), _atk_slot, self, {
							"crit": is_crit, "pierce": 1, "color": col, "knockback": weapon.knockback, "radius": 10.0, "life": 0.9,
						})

	EdwinVFX.spawn_spell_fx(world, spell_id, origin, _atk_facing, target_pos, is_crit, index, self)
	# Ponto focal violeta nas mãos nuas no instante do gesto somático (guia visual §2.2)
	EdwinVFX.spawn_hand_focus(world, origin, focus_col, 1.25 if is_crit else 1.0)
	EdwinVFX.pulse_wild_aura(_wild_aura, 0.45 if is_crit else 0.30)
	_apply_cast_feedback(world, dir, focus_col, is_crit)
	if hits_n > 0:
		_confirm_spell_hit_feel(hits_n, is_crit, index >= 2, dir)
	_gain_mana_stack()
	match spell_id:
		"glacial_ray", "chill_touch":
			AudioManager.play_at("ice_hit", origin, 0.44, 0.12)
		"galvanic_touch", "arcane_missile":
			AudioManager.play_at("zap", origin, 0.38, 0.14)
		"chromatic_orb":
			AudioManager.play_at("explosion" if index >= 2 else "fire", origin, 0.38, 0.14)
		"arcane_bonfire":
			AudioManager.play_at("fire", origin, 0.45, 0.12)
		_:
			AudioManager.play_at("fire", origin, 0.36, 0.15)
	if _queued_switch_slot >= 0:
		var q_slot: int = _queued_switch_slot
		_queued_switch_slot = -1
		if RunData.switch_weapon(q_slot):
			_switch_cd = SWITCH_COOLDOWN


# Resposta corporal da conjuração (recuo, smear da capa, ghosts e câmera).
# Sem hitstop/shudder no vazio — o impacto tátil dispara só via _confirm_spell_hit_feel.
func _apply_cast_feedback(world: Node, dir: Vector2, fx_col: Color, is_crit: bool) -> void:
	var m_cfg: Dictionary = _anim_profile.move_profiles.get(_resolve_move_profile_key(), {})
	if m_cfg.is_empty():
		return
	if _rig != null:
		_rig.impulse_squash(m_cfg.get("squash_impact", Vector2(1.10, 0.91)))
		# Mago recua CONTRA o gesto: a força sai das mãos e empurra o corpo para trás
		_rig.impulse_recoil(-dir * absf(float(m_cfg.get("recoil_impact", 4.0))))
		_rig.impulse_lean(dir.x * float(m_cfg.get("lean_impact", -0.07)))
		_rig.trigger_smear(dir, float(m_cfg.get("smear_px", 14.0)), float(m_cfg.get("smear_dur", 0.08)), fx_col)
		var ghosts_n: int = int(m_cfg.get("ghosts", 0))
		if ghosts_n > 0 and world != null:
			_rig.spawn_ghost(world, global_position - dir * 9.0, Color(fx_col.r, fx_col.g, fx_col.b, 0.38), 0.18, -1.0)

	var dust_n: int = int(m_cfg.get("impact_dust", 0))
	if dust_n > 0 and world != null:
		EnvUtil.make_dust_burst(world, global_position, -dir, Color(0.56, 0.44, 0.78, 0.46), dust_n)

	var cam_kick: float = float(m_cfg.get("cam_kick", 1.8))
	kick_camera(-dir * (maxf(cam_kick, 3.2) if is_crit else cam_kick))
	var z_punch: float = float(m_cfg.get("zoom_punch", 0.0))
	if is_crit:
		punch_zoom(maxf(z_punch, 0.018))
	elif z_punch > 0.0:
		punch_zoom(z_punch)


func _confirm_spell_hit_feel(hit_count: int, is_crit: bool, is_finisher: bool, dir: Vector2) -> void:
	if hit_count <= 0:
		return
	if is_crit:
		AudioManager.play("crit", 0.76, 0.05)
	elif is_finisher:
		AudioManager.play_variant("hit_heavy", 2, 0.72, 0.07)
	else:
		AudioManager.play_variant("hit", 3, 0.66, 0.08)
	add_shake(4.2 if (is_crit or is_finisher) else 2.2)
	if _rig != null:
		_rig.trigger_shudder(2.2 if (is_crit or is_finisher) else 1.4, 0.09, dir)
	GameManager.hitstop(0.028 if (is_crit or is_finisher) else 0.016)


func _resolve_spell_id(move: ComboMove, weapon: WeaponData) -> String:
	const SPELLS := ["flame_dart", "arcane_missile", "chromatic_orb", "glacial_ray", "ember_cone", "arcane_bonfire", "galvanic_touch", "chill_touch"]
	if move != null:
		var w_spell: String = move.weapon_animation.trim_prefix("spell/")
		if w_spell in SPELLS:
			return w_spell
		if move.body_animation in SPELLS:
			return move.body_animation
	match weapon.weapon_type:
		WeaponData.WeaponType.TOME:
			return "ember_cone"
		WeaponData.WeaponType.ORB:
			return "arcane_missile"
		_:
			return "flame_dart"


func _pick_cast_point(dir: Vector2, max_dist: float) -> Vector2:
	var best: Node2D = null
	var best_d: float = max_dist + 80.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var dvec: Vector2 = (e as Node2D).global_position - global_position
		if dvec.length() <= best_d and dvec.normalized().dot(dir) > 0.68:
			best_d = dvec.length()
			best = e as Node2D
	if best != null:
		return best.global_position
	return global_position + dir * max_dist


func _hit_cone_spell(world: Node, _origin: Vector2, dir: Vector2, damage: float, reach: float, half_angle: float, knock_str: float, is_crit: bool, status: String, col: Color) -> Array[Node]:
	var hit_nodes: Array[Node] = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var e_pos: Vector2 = (e as Node2D).global_position
		var dvec: Vector2 = e_pos - global_position
		var dist: float = dvec.length()
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		if dist > reach + er:
			continue
		var close_hit: bool = dist <= 48.0 + er * 0.4 and (dist < 6.0 or dir.dot(dvec.normalized()) > -0.35)
		var cone_vec: Vector2 = e_pos - (global_position - dir * 16.0)
		var vis_vec: Vector2 = (e_pos + Vector2(0, -30.0)) - (_origin - dir * 12.0)
		var ang_tol: float = atan2(er + 6.0, maxf(dist, 16.0))
		var max_ang: float = half_angle + ang_tol
		var in_ground: bool = cone_vec.length() <= 8.0 or absf(dir.angle_to(cone_vec.normalized())) <= max_ang
		var in_visual: bool = vis_vec.length() <= 8.0 or absf(dir.angle_to(vis_vec.normalized())) <= max_ang
		if not close_hit and not in_ground and not in_visual:
			continue
		if not Combat.has_line_of_sight(get_tree(), global_position, e_pos):
			continue
		var eff_kb_str: float = 0.0 if (knock_str < 0.0 and dist < 34.0) else knock_str
		var kb: Vector2 = (dvec.normalized() if dist > 1.0 else dir) * eff_kb_str
		Combat.hit_with_weapon(self, e, damage, _atk_slot, is_crit, kb)
		hit_nodes.append(e)
		if is_instance_valid(e) and not bool(e.get("dead")):
			match status:
				"burn":
					if e.has_method("apply_burn"):
						e.apply_burn(maxf(4.0, damage * 0.25), 2.8)
				"stun":
					if e.has_method("apply_stun"):
						e.apply_stun(0.95)
				"chill_vuln":
					if e.has_method("apply_chill"):
						e.apply_chill(0.34, 3.2)
					if e.has_method("apply_vulnerable"):
						e.apply_vulnerable(3.5)
		BurstFX.spawn(world, (e as Node2D).global_position + Vector2(0, -18), col, 32.0, 6, false, 0.2)
	return hit_nodes


func _erupt_bonfire_zone(world: Node, zone_pos: Vector2, radius: float, burst_dmg: float, is_crit: bool) -> int:
	var hit_n: int = 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var dist: float = (e as Node2D).global_position.distance_to(zone_pos)
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		if dist > radius + er:
			continue
		if not Combat.has_line_of_sight(get_tree(), zone_pos, (e as Node2D).global_position):
			continue
		Combat.hit_with_weapon(self, e, burst_dmg, _atk_slot, is_crit, ((e as Node2D).global_position - zone_pos).normalized() * 90.0)
		hit_n += 1
		if is_instance_valid(e) and not bool(e.get("dead")) and e.has_method("apply_burn"):
			e.apply_burn(maxf(4.0, burst_dmg * 0.35), 2.8)
	if world != null:
		BurstFX.spawn(world, zone_pos, EdwinVFX.COL_FIRE, radius, 16, true, 0.34, "fire-ring")
	return hit_n


func _arc_chain_lightning(world: Node, initial_hits: Array[Node], arc_dmg: float, max_jumps: int, jump_radius: float, is_crit: bool, col: Color) -> void:
	if initial_hits.is_empty() or max_jumps <= 0:
		return
	var visited: Dictionary = {}
	for n in initial_hits:
		if is_instance_valid(n):
			visited[n.get_instance_id()] = true
	var anchor_node: Node2D = initial_hits[0] as Node2D
	if not is_instance_valid(anchor_node):
		return
	var cur_pos: Vector2 = anchor_node.global_position
	var jumps: int = 0
	while jumps < max_jumps:
		var best: Node2D = null
		var best_d: float = jump_radius
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or bool(e.get("dead")) or visited.has(e.get_instance_id()):
				continue
			var d: float = (e as Node2D).global_position.distance_to(cur_pos)
			if d <= best_d and Combat.has_line_of_sight(get_tree(), cur_pos, (e as Node2D).global_position):
				best_d = d
				best = e as Node2D
		if best == null:
			break
		visited[best.get_instance_id()] = true
		var next_pos: Vector2 = best.global_position
		var span_vec: Vector2 = next_pos - cur_pos
		if world != null and span_vec.length() > 4.0:
			LightningFX.spawn(world, cur_pos + Vector2(0, -18), next_pos + Vector2(0, -18), col)
		Combat.hit_with_weapon(self, best, arc_dmg, _atk_slot, is_crit, span_vec.normalized() * 110.0)
		if is_instance_valid(best) and not bool(best.get("dead")) and best.has_method("apply_stun"):
			best.apply_stun(0.55)
		if world != null:
			BurstFX.spawn(world, next_pos + Vector2(0, -18), col, 36.0, 8, true, 0.22, "hit-spark")
		cur_pos = next_pos
		jumps += 1


# Feixe instantâneo (hitscan): acerta todos os inimigos cuja distância perpendicular
# à linha de tiro cabe na largura do feixe, do mais próximo ao mais distante.
func _hit_beam_spell(world: Node, origin: Vector2, dir: Vector2, damage: float, length: float, half_width: float, knock_str: float, is_crit: bool, max_pierce: int, col: Color, origin_visual: Vector2 = Vector2.INF) -> Vector2:
	# `origin` precisa ser a posição NO CHÃO para alcance/parede/LOS; a checagem lateral
	# aceita a menor distância entre a linha no chão e a linha mão->tronco (2.5D).
	var hand_vis_origin: Vector2 = origin_visual if origin_visual.is_finite() else (origin + Vector2(0, -34.0))
	var max_reach: float = length
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon != null and dungeon.has_method("is_point_solid"):
		var step_d: float = 16.0
		while step_d < length:
			if bool(dungeon.is_point_solid(origin + dir * step_d)):
				max_reach = step_d
				break
			step_d += 16.0
	var end_pos: Vector2 = hand_vis_origin + dir * max_reach
	var orth: Vector2 = dir.orthogonal()
	var candidates: Array = []
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var e_pos: Vector2 = (e as Node2D).global_position
		var rel: Vector2 = e_pos - origin
		var rel_vis: Vector2 = (e_pos + Vector2(0, -32.0)) - hand_vis_origin
		var along: float = rel.dot(dir)
		var er: float = float(e.get("radius")) if e.get("radius") != null else 16.0
		if along < -er * 0.75 or along > max_reach + er * 0.35:
			continue
		var perp: float = minf(absf(rel.dot(orth)), absf(rel_vis.dot(orth)))
		if perp > half_width + er + 4.0:
			continue
		if not Combat.has_line_of_sight(get_tree(), origin, e_pos):
			continue
		candidates.append({"node": e, "along": along})
	candidates.sort_custom(func(a, b): return float(a["along"]) < float(b["along"]))

	var hits: int = 0
	for c in candidates:
		if hits >= max_pierce:
			break
		var e: Node = c["node"]
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var chill_bonus: float = 1.30 if (e.get("_chill_time") != null and float(e.get("_chill_time")) > 0.0) else 1.0
		Combat.hit_with_weapon(self, e, damage * chill_bonus * (1.0 - 0.12 * float(hits)), _atk_slot, is_crit, dir * knock_str)
		if is_instance_valid(e) and not bool(e.get("dead")) and e.has_method("apply_chill"):
			e.apply_chill(0.40, 3.0)
		if world != null:
			BurstFX.spawn(world, (e as Node2D).global_position + Vector2(0, -18), col, 44.0, 9, true, 0.26, "frost-bloom")
		hits += 1
		if hits >= max_pierce:
			end_pos = hand_vis_origin + dir * float(c["along"])
	_last_beam_hits = hits
	return end_pos


func _gain_mana_stack() -> void:
	var cap: int = get_mana_stack_cap()
	var gain: int = 2 if (float(RunData.get_attribute("CHA")) > 0 and randf() < float(RunData.get_attribute("CHA")) * 0.04) else 1
	var prev: int = mana_stacks
	mana_stacks = mini(cap, mana_stacks + gain)
	if mana_stacks > prev:
		_add_ult_charge(ULT_CHARGE_PER_STACK)
		if get_parent() != null:
			EdwinVFX.spawn_mana_mote(get_parent(), global_position, mana_stacks, cap)
		if mana_stacks >= cap and prev < cap:
			if get_parent() != null:
				EdwinVFX.spawn_flow_ready(get_parent(), global_position)
			EdwinVFX.pulse_wild_aura(_wild_aura, 1.1)
			EventBus.emit_signal("hint_requested", "Fluxo Arcano carregado! Sua próxima Onda de Choque [Q] tem poder dobrado.", 3.0)


func _on_move_finished() -> void:
	_last_finish_t = Time.get_ticks_msec() * 0.001
	_chained_cast = false
	_atk_move = null
	_atk_weapon = null
	_atk_anim_key = ""
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


func _cancel_attack() -> void:
	EdwinVFX.stop_ember_breath(self)
	_combo.cancel(false)
	_chained_cast = false
	_atk_move = null
	_atk_weapon = null
	_atk_anim_key = ""
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


# ─── Habilidades (Blink Arcano · Onda de Choque · Surto de Magia Selvagem) ────
func _try_dash() -> void:
	if dash_cd > 0.0:
		return
	_cancel_attack()
	var lv: int = clampi(int(RunData.kit_levels.get("dash", 1)), 1, 3)
	var move_in: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var blink_dir: Vector2 = move_in.normalized() if move_in.length() > 0.1 else Vector2.from_angle(facing_angle)
	var max_dist: float = (BLINK_BASE_DIST + float(RunData.get_attribute("INT")) * 4.0) * (1.2 if lv >= 2 else 1.0)
	var start_pos: Vector2 = global_position
	var dest: Vector2 = start_pos

	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	var dist_try: float = max_dist
	while dist_try >= 24.0:
		var cand: Vector2 = start_pos + blink_dir * dist_try
		var blocked: bool = false
		if dungeon != null and dungeon.has_method("is_point_blocked"):
			blocked = bool(dungeon.is_point_blocked(cand))
		elif has_method("test_move") and test_move(global_transform, blink_dir * dist_try):
			blocked = true
		if not blocked:
			dest = cand
			break
		dist_try -= 16.0

	if lv >= 3 and get_parent() != null:
		var pulse_dmg: float = (20.0 + float(RunData.get_attribute("INT")) * 2.5) * RunData.get_elemental_damage_mult()
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not bool(e.get("dead")) and (e as Node2D).global_position.distance_to(start_pos) <= 95.0 + float(e.get("radius")):
				var bd: float = e.take_hit(pulse_dmg, {"crit": true, "color": EdwinVFX.COL_WILD_VIOLET})
				RunData.record_damage("Blink Arcano", bd)

	if get_parent() != null:
		EdwinVFX.spawn_blink(get_parent(), start_pos, dest, lv >= 3)
		# Rastro de corpo inteiro: o quadro atual de Edwin repetido ao longo do trajeto
		EdwinVFX.spawn_blink_trail(_rig, get_parent(), start_pos, dest, lv >= 3)
	EdwinVFX.pulse_wild_aura(_wild_aura, 0.85)
	global_position = dest
	_move_vel = move_in.normalized() * move_speed * RunData.get_move_speed_mult() * 0.88 if move_in.length() > 0.1 else Vector2.ZERO
	_impulse = Vector2.ZERO
	_weave_boost_t = maxf(_weave_boost_t, 0.38)
	_iframes = maxf(_iframes, BLINK_IFRAMES)
	_blink_flash = 0.22
	dash_cd = get_dash_cooldown_max()
	AudioManager.play_at("dodge", dest, 0.75, 0.12)


func _try_active() -> void:
	if active_cd > 0.0:
		return
	_cancel_attack()
	state = HeroState.SKILL
	_skill_time = ACTIVE_TIME
	_skill_dir = Vector2.from_angle(facing_angle)
	active_cd = get_active_cooldown_max()

	var lv: int = clampi(int(RunData.kit_levels.get("active", 1)), 1, 3)
	var empowered: bool = is_arcane_flow_ready()
	if empowered:
		mana_stacks = 0
		if lv >= 3:
			active_cd *= 0.65
	var mult: float = (2.0 if empowered else 1.0) * (1.25 if lv >= 2 else 1.0)
	var radius: float = (165.0 + float(RunData.get_attribute("WIS")) * 4.0) * (1.35 if empowered else 1.0)
	var dmg: float = (26.0 + float(RunData.get_attribute("INT")) * 3.0) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult() * mult
	var push_str: float = 280.0 + float(RunData.get_attribute("WIS")) * 14.0

	if get_parent() != null:
		EdwinVFX.spawn_shockwave(get_parent(), global_position, radius, empowered)
	EdwinVFX.pulse_wild_aura(_wild_aura, 1.6 if empowered else 1.0)
	AudioManager.play_at("explosion" if empowered else "zap", global_position, 0.8, 0.08)
	add_shake(6.5 if empowered else 4.0)

	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var dvec: Vector2 = (e as Node2D).global_position - global_position
		if dvec.length() <= radius + float(e.get("radius")):
			if Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
				var kb: Vector2 = dvec.normalized() * push_str if dvec.length() > 0.1 else Vector2.RIGHT * push_str
				var dealt: float = e.take_hit(dmg, {"crit": empowered, "knockback": kb, "color": EdwinVFX.COL_WILD_LIGHT if empowered else EdwinVFX.COL_WILD_CYAN})
				RunData.record_damage("Onda de Choque", dealt)
				RunData.active_skill_hits += 1
				if e.has_method("apply_vulnerable"):
					e.apply_vulnerable(4.0 if lv >= 2 else 3.0)
				if empowered and lv >= 3 and e.has_method("apply_stun"):
					e.apply_stun(1.2)


func _try_switch(slot: int) -> void:
	if _switch_cd > 0.0:
		return
	if _combo.is_attacking() and not _combo._hit_emitted:
		_queued_switch_slot = slot
		return
	if RunData.switch_weapon(slot):
		_switch_cd = SWITCH_COOLDOWN


func _try_switch_cycle(direction: int) -> void:
	if _switch_cd > 0.0:
		return
	if _combo.is_attacking() and not _combo._hit_emitted:
		_queued_switch_slot = posmod(RunData.active_slot + direction, 3)
		return
	if RunData.cycle_weapon(direction):
		_switch_cd = SWITCH_COOLDOWN


func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
	if not combat_enabled:
		return
	var weaving: bool = _combo.is_attacking() and _combo._hit_emitted
	_cancel_attack()
	if weaving:
		_combo.cancel(true)
		_weave_boost_t = 0.45
	_switch_flash = 0.20
	AudioManager.play("switch", 0.5, 0.08)


func _add_ult_charge(amount: float) -> void:
	if _ult_active:
		return
	RunData.ultimate_charge = minf(100.0, RunData.ultimate_charge + amount * RunData.get_ult_charge_mult())
	EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)


func _on_enemy_killed(_enemy: Node) -> void:
	_add_ult_charge(ULT_CHARGE_PER_KILL)


func roll_wild_surge_id() -> String:
	var pool: Array = []
	var total: int = 0
	for entry in SURGE_WEIGHTS:
		var sid: String = String(entry["id"])
		if sid == "polymorph_dwarf" and dwarf_polymorph_used:
			continue
		var w: int = int(entry["weight"])
		total += w
		pool.append({"id": sid, "acc": total})
	if total <= 0:
		return "meteor_swarm"
	var pick: int = randi_range(1, total)
	for entry in pool:
		if pick <= int(entry["acc"]):
			return String(entry["id"])
	return "meteor_swarm"


func _try_ultimate() -> void:
	if _ult_active or RunData.ultimate_charge < 100.0:
		return
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	var outcome_id: String = roll_wild_surge_id()
	trigger_wild_surge_outcome(outcome_id)


func trigger_wild_surge_outcome(outcome_id: String) -> void:
	last_surge_id = outcome_id
	var world: Node = get_parent()
	AudioManager.play("ultimate", 0.95, 0.0)
	add_shake(7.5)
	EdwinVFX.pulse_wild_aura(_wild_aura, 1.8)
	EventBus.emit_signal("ultimate_activated")

	match outcome_id:
		"meteor_swarm":
			_ult_active = true
			_ult_time = ULT_DURATION
			_meteor_t = 0.05
			EventBus.emit_signal("hint_requested", "SURTO SELVAGEM: Chuva de Meteoros! Bombardeio arcano por 5 s.", 3.2)
		"prismatic_spray":
			_cast_prismatic_spray(world)
			EventBus.emit_signal("hint_requested", "SURTO SELVAGEM: Rajada Prismática! 7 feixes arcanos varrem a arena.", 3.2)
		"spontaneous_ignition":
			_cast_spontaneous_ignition(world)
			EventBus.emit_signal("hint_requested", "SURTO SELVAGEM: Ignição Espontânea & 3 Reflexos Ilusórios!", 3.2)
		"grease_and_missiles":
			_cast_grease_and_missiles(world)
			EventBus.emit_signal("hint_requested", "SURTO SELVAGEM: Engasgo de Graxa & 8 Mísseis Erráticos!", 3.2)
		"polymorph_dwarf":
			_activate_polymorph_dwarf(world)


func _spawn_meteor_strike() -> void:
	var world: Node = get_parent()
	if world == null:
		return
	var target_pos: Vector2 = global_position + Vector2.from_angle(facing_angle) * 220.0
	var best: Node2D = null
	var best_d: float = 520.0
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and not bool(e.get("dead")):
			var d: float = (e as Node2D).global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = e as Node2D
	if best != null:
		target_pos = best.global_position + Vector2(randf_range(-28, 28), randf_range(-28, 28))
	Telegraph.spawn_circle(world, target_pos, 96.0, 0.32, Color(1.0, 0.45, 0.18))
	var dmg: float = (45.0 + float(RunData.get_attribute("INT")) * 3.5) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult()
	var tw: Tween = create_tween()
	tw.tween_interval(0.32)
	tw.tween_callback(func():
		if not is_inside_tree() or get_parent() == null:
			return
		EdwinVFX.spawn_wild_surge(world, "meteor_swarm", global_position, facing_angle, {"target_pos": target_pos})
		AudioManager.play_at("explosion", target_pos, 0.72, 0.12)
		add_shake(5.0)
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not bool(e.get("dead")) and (e as Node2D).global_position.distance_to(target_pos) <= 98.0 + float(e.get("radius")):
				var md: float = e.take_hit(dmg, {"crit": true, "color": Color(1.0, 0.52, 0.2)})
				RunData.record_damage("Chuva de Meteoros", md)
		_try_ignite_grease_near(target_pos, 110.0)
		HazardZone.spawn(world, target_pos, 66.0, 2.6, 8.0 * RunData.get_elemental_damage_mult(), 0.55, Color(1.0, 0.45, 0.18), false)
	)


func _cast_prismatic_spray(world: Node) -> void:
	if world == null:
		return
	EdwinVFX.spawn_wild_surge(world, "prismatic_spray", global_position, facing_angle)
	AudioManager.play_at("explosion", global_position, 0.85, 0.08)
	var dmg: float = (52.0 + float(RunData.get_attribute("INT")) * 4.2) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult()
	var base_dir: Vector2 = Vector2.from_angle(facing_angle)
	var hit_count: int = 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(e) or bool(e.get("dead")):
			continue
		var dvec: Vector2 = (e as Node2D).global_position - global_position
		if dvec.length() > 330.0 + float(e.get("radius")):
			continue
		if dvec.length() > 10.0 and absf(base_dir.angle_to(dvec.normalized())) > 0.78:
			continue
		if not Combat.has_line_of_sight(get_tree(), global_position, (e as Node2D).global_position):
			continue
		var col: Color = EdwinVFX.PRISMATIC_COLORS[hit_count % EdwinVFX.PRISMATIC_COLORS.size()]
		var dealt: float = e.take_hit(dmg, {"crit": true, "knockback": dvec.normalized() * 210.0, "color": col})
		RunData.record_damage("Rajada Prismática", dealt)
		if is_instance_valid(e) and not bool(e.get("dead")):
			match hit_count % 5:
				0:
					if e.has_method("apply_burn"):
						e.apply_burn(10.0, 3.0)
				1:
					if e.has_method("apply_chill"):
						e.apply_chill(0.42, 3.2)
				2:
					if e.has_method("apply_poison"):
						e.apply_poison(6.0, 0.18, 4.0)
				3:
					if e.has_method("apply_stun"):
						e.apply_stun(1.2)
				_:
					if e.has_method("apply_vulnerable"):
						e.apply_vulnerable(4.0)
		hit_count += 1


func _cast_spontaneous_ignition(world: Node) -> void:
	if world != null:
		EdwinVFX.spawn_wild_surge(world, "spontaneous_ignition", global_position, facing_angle)
		AudioManager.play_at("explosion", global_position, 0.9, 0.08)
		var dmg: float = (42.0 + float(RunData.get_attribute("INT")) * 3.4) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult()
		for e in get_tree().get_nodes_in_group("enemy"):
			if not is_instance_valid(e) or bool(e.get("dead")):
				continue
			var dvec: Vector2 = (e as Node2D).global_position - global_position
			if dvec.length() <= 145.0 + float(e.get("radius")):
				var kb: Vector2 = (dvec.normalized() if dvec.length() > 0.1 else Vector2.RIGHT) * 300.0
				var dealt: float = e.take_hit(dmg, {"crit": true, "knockback": kb, "color": EdwinVFX.COL_FIRE})
				RunData.record_damage("Ignição Espontânea", dealt)
				if is_instance_valid(e) and not bool(e.get("dead")) and e.has_method("apply_burn"):
					e.apply_burn(7.0, 3.0)
		_try_ignite_grease_near(global_position, 155.0)
	_spawn_mirror_images()


func _spawn_mirror_images() -> void:
	_clear_mirrors()
	_mirror_charges = 3
	_mirror_time = MIRROR_DURATION
	var tex: Texture2D = _tex_dwarf if is_dwarf else _tex_human
	for i in range(3):
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(SPRITE_SCALE * 0.92, SPRITE_SCALE * 0.92)
		sp.position = Vector2(0, -42)
		sp.material = EdwinVFX.make_mirror_material()
		sp.modulate = Color(0.75, 0.65, 1.0, 0.72)
		sp.z_index = 2
		add_child(sp)
		_mirror_sprites.append(sp)


func _update_mirrors(delta: float) -> void:
	if _mirror_sprites.is_empty():
		return
	_mirror_angle += delta * 2.8
	var count: int = _mirror_sprites.size()
	# Os Reflexos Ilusórios copiam o quadro vivo do rig (andam/conjuram junto com Edwin)
	var live_tex: Texture2D = null
	var live_offset: Vector2 = Vector2.ZERO
	var live_flip: bool = false
	if _rig != null and is_instance_valid(_rig) and _rig.sprite != null:
		var sf: SpriteFrames = _rig.sprite.sprite_frames
		if sf != null and sf.has_animation(_rig.sprite.animation) and sf.get_frame_count(_rig.sprite.animation) > 0:
			var idx: int = clampi(_rig.sprite.frame, 0, sf.get_frame_count(_rig.sprite.animation) - 1)
			live_tex = sf.get_frame_texture(_rig.sprite.animation, idx)
			live_offset = _rig.sprite.offset
			live_flip = _rig.sprite.flip_h
	for i in range(count):
		var sp: Sprite2D = _mirror_sprites[i]
		if not is_instance_valid(sp):
			continue
		if live_tex != null:
			sp.texture = live_tex
			sp.offset = live_offset
			sp.flip_h = live_flip
		var a: float = _mirror_angle + (float(i) * TAU / maxf(1.0, float(count)))
		var base_y: float = 0.0 if live_tex != null else -34.0
		sp.position = Vector2(cos(a) * 34.0, base_y + sin(a) * 14.0 * (0.4 if live_tex != null else 1.0))
		sp.z_index = 3 if sin(a) > 0.0 else -1


func _consume_mirror_image() -> void:
	_mirror_charges = maxi(0, _mirror_charges - 1)
	if not _mirror_sprites.is_empty():
		var last: Sprite2D = _mirror_sprites.pop_back()
		if is_instance_valid(last):
			last.queue_free()
	if _mirror_charges <= 0:
		_mirror_time = 0.0
	_iframes = maxf(_iframes, 0.35)
	AudioManager.play("dodge", 0.85, 0.14)
	if get_parent() != null:
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -28), EdwinVFX.COL_WILD_LIGHT, 52.0, 12, true, 0.28)
		FloatText.spawn(get_parent(), global_position + Vector2(0, -96), "REFLEXO!", EdwinVFX.COL_WILD_LIGHT, 18)


func _clear_mirrors() -> void:
	for sp in _mirror_sprites:
		if is_instance_valid(sp):
			sp.queue_free()
	_mirror_sprites.clear()
	_mirror_charges = 0
	_mirror_time = 0.0


func _cast_grease_and_missiles(world: Node) -> void:
	if world == null:
		return
	var pos: Vector2 = global_position
	var slick: Node2D = EdwinVFX.spawn_grease_puddle(world, pos, GREASE_RADIUS, GREASE_DURATION)
	if slick != null:
		_grease_puddles.append({"node": slick, "pos": pos, "radius": GREASE_RADIUS, "time": GREASE_DURATION})
	var dmg: float = (18.0 + float(RunData.get_attribute("INT")) * 1.8) * RunData.get_forge_damage_mult() * RunData.get_elemental_damage_mult()
	var origin: Vector2 = global_position + ATTACK_ORIGIN
	for i in range(8):
		var ang: float = facing_angle + (float(i) / 8.0) * TAU
		HeroProjectile.spawn(world, origin, Vector2.from_angle(ang), 520.0, dmg, _atk_slot, self, {
			"crit": false, "homing": 9.5, "color": EdwinVFX.COL_WILD_VIOLET, "knockback": 85.0, "radius": 8.0, "life": 1.35, "spell_id": "arcane_missile",
		})


func _tick_grease_puddles(delta: float) -> void:
	if _grease_puddles.is_empty():
		return
	_grease_slow_t -= delta
	var keep: Array[Dictionary] = []
	for p in _grease_puddles:
		p["time"] = float(p["time"]) - delta
		if float(p["time"]) > 0.0 and is_instance_valid(p.get("node")):
			keep.append(p)
	_grease_puddles = keep
	if _grease_slow_t > 0.0:
		return
	_grease_slow_t = 0.25
	for p in _grease_puddles:
		var center: Vector2 = p["pos"]
		var rad: float = float(p["radius"])
		for e in get_tree().get_nodes_in_group("enemy"):
			if is_instance_valid(e) and not bool(e.get("dead")) and (e as Node2D).global_position.distance_to(center) <= rad + float(e.get("radius")):
				if e.has_method("apply_chill"):
					e.apply_chill(0.60, 0.45)


func _try_ignite_grease_near(pos: Vector2, hit_rad: float) -> void:
	if _grease_puddles.is_empty() or get_parent() == null:
		return
	var remain: Array[Dictionary] = []
	var ignited := false
	for p in _grease_puddles:
		var gp: Vector2 = p["pos"]
		var grad: float = float(p["radius"])
		if gp.distance_to(pos) <= grad + hit_rad:
			ignited = true
			var node: Node2D = p.get("node") as Node2D
			if is_instance_valid(node):
				node.queue_free()
			BurstFX.spawn(get_parent(), gp, EdwinVFX.COL_FIRE, grad + 25.0, 22, true, 0.42, "fire-ring")
			AudioManager.play_at("explosion", gp, 0.78, 0.1)
			var gdmg: float = (34.0 + float(RunData.get_attribute("INT")) * 2.5) * RunData.get_elemental_damage_mult()
			for e in get_tree().get_nodes_in_group("enemy"):
				if is_instance_valid(e) and not bool(e.get("dead")) and (e as Node2D).global_position.distance_to(gp) <= grad + 25.0 + float(e.get("radius")):
					var dealt: float = e.take_hit(gdmg, {"crit": true, "color": EdwinVFX.COL_FIRE})
					RunData.record_damage("Graxa Inflamada", dealt)
					if is_instance_valid(e) and not bool(e.get("dead")) and e.has_method("apply_burn"):
						e.apply_burn(7.0, 3.0)
		else:
			remain.append(p)
	if ignited:
		_grease_puddles = remain


func _activate_polymorph_dwarf(world: Node) -> void:
	dwarf_polymorph_used = true
	if is_dwarf:
		return
	is_dwarf = true
	_anim_profile = EdwinAnimData.build_anim_profile(true)
	if _rig != null:
		_rig.profile = _anim_profile
		if _rig.shadow != null:
			_rig.shadow.scale = Vector2(0.90, 0.90)
		# A aura precisa reencaixar na silhueta troncuda (~4,5 cabeças) da Forma Anão
		_clear_wild_aura()
		_wild_aura = EdwinVFX.create_wild_aura(_rig.body_pivot, true)
		EdwinVFX.pulse_wild_aura(_wild_aura, 1.8)
	if _body_col_shape != null:
		_body_col_shape.radius = _base_body_radius * DWARF_HURTBOX_MULT
	for sp in _mirror_sprites:
		if is_instance_valid(sp):
			sp.texture = _tex_dwarf
	if world != null:
		EdwinVFX.spawn_wild_surge(world, "polymorph_dwarf", global_position, facing_angle)
		FloatText.spawn(world, global_position + Vector2(0, -104), "POLIMORFIA: ANÃO! (-28% HURTBOX)", EdwinVFX.COL_WILD_LIGHT, 18)
	EventBus.emit_signal("hint_requested", "SURTO RARO (3%): Polimorfia Selvagem! Você virou Anão até o fim da run (-28% Hurtbox).", 4.5)
	form_changed.emit(true)


func _clear_wild_aura() -> void:
	for key in ["ground_glow", "back_aura", "front_wisps", "motes"]:
		var node: Node = _wild_aura.get(key)
		if node != null and is_instance_valid(node):
			node.queue_free()
	_wild_aura = {}


func _end_ultimate() -> void:
	_ult_active = false


func _on_before_die() -> void:
	_cancel_attack()
	_ult_active = false
	_clear_mirrors()
	EdwinVFX.update_wild_aura(_wild_aura, 1.0, 0.0, false, 0.0, Vector2.ZERO)
