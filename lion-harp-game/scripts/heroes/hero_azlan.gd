# scripts/heroes/hero_azlan.gd
# Azlan — Leonino Fighter, único herói jogável do protótipo 2D.
# Kit (GDD v3.0, seção 5):
#   Dash     Passo do Predador   — Espaço; i-frames; escala com DEX
#   Passiva  Maestria de Troca   — trocar de arma: próximo ataque crítico + empurrão (FOR)
#   Ativa    Ponteiro de Ferro   — Q / botão direito; estocada perfurante que aplica Vulnerabilidade
#   Ultimate Desafiando a Morte  — R / Shift; imortal por 6 s e golpes curam; carga por abates e trocas
# A cena é montada em código (_build_nodes) para não depender de nós criados no editor.
class_name HeroAzlan
extends CharacterBody2D

@export var move_speed: float = 235.0
@export var combat_enabled: bool = true
@export var sprite_default: Texture2D
@export var sprite_ultimate: Texture2D

const SPRITE_DIR: String = "res://assets/sprites/game2d/"
const WEAPON_TEX: Dictionary = {0: "weapon_sword", 1: "weapon_axe", 2: "weapon_spear"}
const SPRITE_SCALE: float = 0.5
const HAND_HEIGHT: float = 44.0
const ATTACK_ORIGIN: Vector2 = Vector2(0, -18)

const DASH_SPEED: float = 820.0
const DASH_TIME: float = 0.18
const DASH_COOLDOWN_BASE: float = 0.9
const HIT_IFRAMES: float = 0.5
const SWITCH_COOLDOWN: float = 0.2
const ACTIVE_COOLDOWNS: Array = [6.0, 4.5, 3.5]
const ACTIVE_LENGTH: float = 235.0
const ULT_DURATION: float = 6.0
const ULT_CHARGE_PER_KILL: float = 2.5
const ULT_CHARGE_PER_SWITCH: float = 8.0
const ULT_HEAL_PER_HIT: float = 2.0
const ULT_HEAL_CAP_PER_SWING: float = 10.0

enum HeroState {IDLE, MOVING, DASHING, ATTACKING, SKILL, DEAD}

var state: HeroState = HeroState.IDLE
var facing_angle: float = 0.0
var dash_cd: float = 0.0
var active_cd: float = 0.0
var current_interactable: Node = null
var input_locked: bool = false

var _switch_cd: float = 0.0
var _iframes: float = 0.0
var _dash_time: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _ult_active: bool = false
var _ult_time: float = 0.0
var _dealt_since_switch: bool = false
var _impulse: Vector2 = Vector2.ZERO
var _skill_time: float = 0.0
var _skill_dir: Vector2 = Vector2.RIGHT
var _shake: float = 0.0
var _walk_t: float = 0.0
var _hurt_flash: float = 0.0

# Golpe em andamento (capturado no início do golpe)
var _atk_move: ComboMove = null
var _atk_weapon: WeaponData = null
var _atk_slot: int = 0
var _atk_index: int = 0
var _atk_t: float = 0.0
var _atk_dur: float = 0.3
var _atk_hit_frac: float = 0.5
var _atk_facing: float = 0.0
var _atk_crit_flag: bool = false
var _atk_kb_mult: float = 1.0

# Nós
var _body_pivot: Node2D
var _sprite: Sprite2D
var _weapon_pivot: Node2D
var _weapon_sprite: Sprite2D
var _camera: Camera2D
var _light: PointLight2D
var _combo: ComboSystem
var _tex_default: Texture2D
var _tex_ult: Texture2D


func _ready() -> void:
	add_to_group("hero")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	_build_nodes()
	EventBus.weapon_switched.connect(_on_weapon_switched)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.screen_shake_requested.connect(add_shake)
	_update_weapon_visual()


func _build_nodes() -> void:
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	col.shape = circle
	add_child(col)

	_tex_default = sprite_default if sprite_default != null else load(SPRITE_DIR + "azlan.png")
	_tex_ult = sprite_ultimate if sprite_ultimate != null else load(SPRITE_DIR + "azlan_raged.png")

	_body_pivot = Node2D.new()
	add_child(_body_pivot)
	_sprite = Sprite2D.new()
	_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_body_pivot.add_child(_sprite)
	_set_body_texture(_tex_default)

	_weapon_pivot = Node2D.new()
	_weapon_pivot.position = Vector2(0, -HAND_HEIGHT)
	_body_pivot.add_child(_weapon_pivot)
	_weapon_sprite = Sprite2D.new()
	_weapon_sprite.scale = Vector2(0.85, 0.85)
	_weapon_pivot.add_child(_weapon_sprite)

	_camera = Camera2D.new()
	_camera.position = Vector2(0, -40)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.0
	add_child(_camera)
	_camera.make_current()

	_light = LightUtil.make_light(Color(1.0, 0.85, 0.65), 0.9, 2.6)
	_light.position = Vector2(0, -40)
	_light.visible = false
	add_child(_light)

	_combo = ComboSystem.new()
	add_child(_combo)
	_combo.move_started.connect(_on_move_started)
	_combo.move_hit.connect(_on_move_hit)
	_combo.move_finished.connect(_on_move_finished)


func _set_body_texture(tex: Texture2D) -> void:
	_sprite.texture = tex
	if tex != null:
		_sprite.offset = Vector2(0, -tex.get_height() * 0.5)


# ─── Configuração externa ────────────────────────────────────────────────────
func set_camera_limits(rect: Rect2) -> void:
	_camera.limit_left = int(rect.position.x)
	_camera.limit_top = int(rect.position.y)
	_camera.limit_right = int(rect.end.x)
	_camera.limit_bottom = int(rect.end.y)


func set_light_enabled(enabled: bool) -> void:
	_light.visible = enabled


func snap_camera() -> void:
	_camera.reset_smoothing()


func is_dead() -> bool:
	return state == HeroState.DEAD


func is_ultimate_active() -> bool:
	return _ult_active


func get_ult_time_left() -> float:
	return _ult_time


func get_dash_cooldown_max() -> float:
	var lvl: int = int(RunData.kit_levels["dash"])
	var kit_mult: float = [1.0, 0.7, 0.55][clampi(lvl - 1, 0, 2)]
	return DASH_COOLDOWN_BASE * kit_mult * maxf(0.5, 1.0 - RunData.get_attribute("DEX") * 0.015)


func get_active_cooldown_max() -> float:
	return ACTIVE_COOLDOWNS[clampi(int(RunData.kit_levels["active"]) - 1, 0, 2)]


# ─── Input ───────────────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if state == HeroState.DEAD or input_locked:
		return
	if event.is_action_pressed("interact") and current_interactable != null and is_instance_valid(current_interactable):
		current_interactable.interact(self)
		get_viewport().set_input_as_handled()
		return
	if not combat_enabled:
		return
	if event.is_action_pressed("attack"):
		_try_attack()
	elif event.is_action_pressed("dash"):
		_try_dash()
	elif event.is_action_pressed("active_skill"):
		_try_active()
	elif event.is_action_pressed("ultimate"):
		_try_ultimate()
	elif event.is_action_pressed("weapon_next"):
		_try_switch_cycle(1)
	elif event.is_action_pressed("weapon_prev"):
		_try_switch_cycle(-1)
	else:
		for i in range(RunData.MAX_WEAPON_SLOTS):
			if event.is_action_pressed("weapon_slot_%d" % (i + 1)):
				_try_switch(i)
				break


# ─── Loop ────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	if state == HeroState.DEAD:
		velocity = Vector2.ZERO
		return
	_update_aim()
	var input_dir: Vector2 = Vector2.ZERO
	if not input_locked:
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	match state:
		HeroState.DASHING:
			velocity = _dash_dir * DASH_SPEED * (1.0 + RunData.get_attribute("DEX") * 0.01)
			_dash_time -= delta
			if _dash_time <= 0.0:
				state = HeroState.IDLE
		HeroState.SKILL:
			velocity = _skill_dir * 620.0
			_skill_time -= delta
			if _skill_time <= 0.0:
				state = HeroState.IDLE
		_:
			var speed: float = move_speed * RunData.get_move_speed_mult()
			if _combo.is_attacking():
				speed *= 0.45
			velocity = input_dir * speed + _impulse
			if not _combo.is_attacking():
				state = HeroState.MOVING if input_dir != Vector2.ZERO else HeroState.IDLE
			# Segurar o botão de ataque mantém os golpes (conforto de survivor-like)
			if combat_enabled and not input_locked and Input.is_action_pressed("attack") and not _combo.is_attacking():
				_try_attack()
	_impulse = _impulse.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
	move_and_slide()
	if combat_enabled:
		var regen: float = RunData.get_regen_per_second()
		if regen > 0.0 and RunData.hp < RunData.max_hp:
			RunData.hp = minf(RunData.hp + regen * delta, RunData.max_hp)
	_update_interactable()


func _process(delta: float) -> void:
	_animate(delta)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 30.0)
		var amount: float = _shake if bool(SaveManager.get_setting("screen_shake")) else 0.0
		_camera.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))
	else:
		_camera.offset = Vector2.ZERO


func _tick_timers(delta: float) -> void:
	dash_cd = maxf(0.0, dash_cd - delta)
	active_cd = maxf(0.0, active_cd - delta)
	_switch_cd = maxf(0.0, _switch_cd - delta)
	_iframes = maxf(0.0, _iframes - delta)
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	if _ult_active:
		_ult_time -= delta
		if _ult_time <= 0.0:
			_end_ultimate()


func _update_aim() -> void:
	if input_locked:
		return
	var to_mouse: Vector2 = get_global_mouse_position() - (global_position + ATTACK_ORIGIN)
	if to_mouse.length() > 4.0:
		facing_angle = to_mouse.angle()


func _update_interactable() -> void:
	var best: Node = null
	var best_d: float = INF
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n.has_method("can_interact") or not n.can_interact():
			continue
		var d: float = n.global_position.distance_to(global_position)
		if d < float(n.interact_radius) and d < best_d:
			best_d = d
			best = n
	current_interactable = best


# ─── Animação procedural (corpo + arma) ──────────────────────────────────────
func _animate(delta: float) -> void:
	var facing_left: bool = cos(facing_angle) < 0.0
	_sprite.flip_h = facing_left
	var moving: bool = state == HeroState.MOVING
	if moving:
		_walk_t += delta * 11.0
		_body_pivot.position.y = -absf(sin(_walk_t)) * 4.0
		_body_pivot.rotation = sin(_walk_t) * 0.04
	else:
		_walk_t = 0.0
		_body_pivot.position.y = lerpf(_body_pivot.position.y, 0.0, 0.3)
		_body_pivot.rotation = lerpf(_body_pivot.rotation, 0.0, 0.3)

	# Cor do corpo: dash, dano, invulnerável, ultimate
	var c: Color = Color(1, 1, 1, 1)
	if state == HeroState.DASHING:
		c = Color(1.6, 1.6, 1.6, 0.85)
	elif _hurt_flash > 0.0:
		c = Color(1.8, 0.5, 0.5)
	elif _iframes > 0.0 and int(_iframes * 20.0) % 2 == 0:
		c = Color(1, 1, 1, 0.55)
	if _ult_active:
		c = c * Color(1.25, 1.05, 0.9)
	_sprite.modulate = c

	# Arma
	_weapon_sprite.flip_v = facing_left
	var glow: bool = bool(RunData.peek_attack_flag("guaranteed_crit", false))
	_weapon_sprite.modulate = Color(1.8, 1.5, 0.9) if glow else Color(1, 1, 1)
	if _atk_move != null:
		_atk_t += delta
		_pose_attack()
	else:
		var side: float = 1.0 if not facing_left else -1.0
		_weapon_pivot.rotation = lerp_angle(_weapon_pivot.rotation, facing_angle + 0.55 * side, 0.35)
		_weapon_pivot.position = _weapon_pivot.position.lerp(Vector2(0, -HAND_HEIGHT), 0.3)
	queue_redraw()


func _pose_attack() -> void:
	var p: float = clampf(_atk_t / maxf(_atk_dur, 0.01), 0.0, 1.0)
	var k: float = clampf(p / maxf(_atk_hit_frac, 0.05), 0.0, 1.0)
	k = 1.0 - pow(1.0 - k, 3.0)
	var dir: Vector2 = Vector2.from_angle(_atk_facing)
	var shape: String = _move_shape(_atk_move)
	match shape:
		"thrust":
			_weapon_pivot.rotation = _atk_facing
			var push: float = sin(k * PI * 0.5) * 34.0 * (1.0 - clampf((p - _atk_hit_frac) * 2.0, 0.0, 1.0))
			_weapon_pivot.position = Vector2(0, -HAND_HEIGHT) + dir * push
		"spin":
			_weapon_pivot.rotation = _atk_facing + TAU * k
			_weapon_pivot.position = Vector2(0, -HAND_HEIGHT * 0.8)
		_:
			var arc: float = _move_arc(_atk_move, _atk_weapon)
			var a0: float = _atk_facing - arc * 0.5
			var a1: float = _atk_facing + arc * 0.5
			if _atk_move.body_animation == "swing_vertical":
				var tmp: float = a0
				a0 = a1
				a1 = tmp
			_weapon_pivot.rotation = lerpf(a0, a1, k)
			_weapon_pivot.position = Vector2(0, -HAND_HEIGHT) + dir * 8.0


func _draw() -> void:
	# Sombra de contato
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, 22.0, Color(0, 0, 0, 0.4))
	if _ult_active:
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 40, Color(1.0, 0.35, 0.2, 0.8), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ─── Ataque com armas ────────────────────────────────────────────────────────
func _try_attack() -> void:
	if state == HeroState.DASHING or state == HeroState.SKILL or state == HeroState.DEAD:
		return
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null:
		return
	_combo.request_attack(weapon, RunData.get_attack_speed_mult())


func _move_shape(move: ComboMove) -> String:
	match move.body_animation:
		"thrust":
			return "thrust"
		"spin_360":
			return "spin"
	return "arc"


func _move_arc(move: ComboMove, weapon: WeaponData) -> float:
	if weapon != null and weapon.weapon_type == WeaponData.WeaponType.AXE:
		return deg_to_rad(150.0)
	if move.body_animation == "swing_vertical":
		return deg_to_rad(110.0)
	return deg_to_rad(130.0)


func _on_move_started(move: ComboMove, weapon: WeaponData, index: int, duration: float) -> void:
	state = HeroState.ATTACKING
	_atk_move = move
	_atk_weapon = weapon
	_atk_slot = RunData.active_slot
	_atk_index = index
	_atk_t = 0.0
	_atk_dur = duration
	_atk_hit_frac = clampf((move.damage_frame / 60.0) / maxf(move.duration, 0.01), 0.1, 0.95)
	_atk_facing = facing_angle
	# Flags da Maestria de Troca: consumidas UMA vez por golpe e compartilhadas entre os alvos
	_atk_crit_flag = bool(RunData.consume_attack_flag("guaranteed_crit", false))
	_atk_kb_mult = float(RunData.consume_attack_flag("knockback_multiplier", 1.0))
	if move.movement_impulse.x != 0.0:
		_impulse = Vector2.from_angle(_atk_facing) * move.movement_impulse.x * 6.0
	match _move_shape(move):
		"thrust":
			AudioManager.play("thrust", 0.7)
		"spin":
			AudioManager.play("swing_heavy", 0.8)
		_:
			AudioManager.play("swing_heavy" if weapon.weapon_type == WeaponData.WeaponType.AXE else "swing", 0.7)


func _on_move_hit(move: ComboMove, weapon: WeaponData, _index: int) -> void:
	var origin: Vector2 = global_position
	var shape: String = _move_shape(move)
	var targets: Array = []
	var fx_parent: Node = get_parent()
	var fx_pos: Vector2 = global_position + ATTACK_ORIGIN
	match shape:
		"thrust":
			var dir: Vector2 = Vector2.from_angle(_atk_facing)
			var length: float = weapon.reach * 1.15
			targets = Combat.enemies_in_line(get_tree(), origin, dir, length, 24.0)
			SlashFX.spawn(fx_parent, fx_pos, "thrust", _atk_facing, 0.0, length, weapon.accent_color)
		"spin":
			targets = Combat.enemies_in_arc(get_tree(), origin, _atk_facing, TAU, weapon.reach * 1.05)
			SlashFX.spawn(fx_parent, fx_pos, "spin", _atk_facing, TAU, weapon.reach * 1.05, weapon.accent_color)
		_:
			var arc: float = _move_arc(move, weapon)
			targets = Combat.enemies_in_arc(get_tree(), origin, _atk_facing, arc, weapon.reach)
			SlashFX.spawn(fx_parent, fx_pos, "arc", _atk_facing, arc, weapon.reach, weapon.accent_color)
	if targets.is_empty():
		return
	var base: float = Combat.base_weapon_damage(weapon, move.damage_multiplier)
	var passive_lvl: int = int(RunData.kit_levels["passive"])
	var crit_mult: float = [2.0, 2.5, 3.0][clampi(passive_lvl - 1, 0, 2)]
	var healed: float = 0.0
	var any_crit: bool = false
	for e in targets:
		var crit: bool = _atk_crit_flag or randf() < RunData.get_crit_chance()
		any_crit = any_crit or crit
		var dmg: float = base * (crit_mult if crit else 1.0) * randf_range(0.92, 1.08)
		var kb_dir: Vector2 = (e.global_position - origin).normalized()
		var kb: Vector2 = kb_dir * weapon.knockback * _atk_kb_mult
		Combat.hit_with_weapon(self, e, dmg, _atk_slot, crit, kb)
		if _ult_active and healed < ULT_HEAL_CAP_PER_SWING:
			healed += ULT_HEAL_PER_HIT
	_dealt_since_switch = true
	AudioManager.play("crit" if any_crit else "hit", 0.75)
	add_shake(4.0 if any_crit else 2.0)
	if healed > 0.0:
		heal(healed, false)


func _on_move_finished() -> void:
	_atk_move = null
	if state == HeroState.ATTACKING:
		state = HeroState.IDLE


func _cancel_attack() -> void:
	_combo.cancel(false)
	_atk_move = null


# ─── Dash ────────────────────────────────────────────────────────────────────
func _try_dash() -> void:
	if dash_cd > 0.0 or state == HeroState.DASHING or state == HeroState.DEAD:
		return
	var dir: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(facing_angle)
	_cancel_attack()
	var lvl: int = int(RunData.kit_levels["dash"])
	_dash_dir = dir.normalized()
	_dash_time = DASH_TIME * [1.0, 1.2, 1.35][clampi(lvl - 1, 0, 2)]
	_iframes = maxf(_iframes, _dash_time + 0.06)
	dash_cd = get_dash_cooldown_max()
	state = HeroState.DASHING
	AudioManager.play("dash", 0.7)
	_spawn_afterimages()


func _spawn_afterimages() -> void:
	for i in range(3):
		var ghost := Sprite2D.new()
		ghost.texture = _sprite.texture
		ghost.flip_h = _sprite.flip_h
		ghost.scale = _sprite.scale
		ghost.offset = _sprite.offset
		ghost.modulate = Color(1.0, 0.75, 0.4, 0.5)
		get_parent().add_child(ghost)
		ghost.global_position = global_position + _body_pivot.position
		var tw: Tween = ghost.create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_property(ghost, "global_position", global_position + _dash_dir * (40.0 + i * 50.0), 0.05)
		tw.tween_property(ghost, "modulate:a", 0.0, 0.25)
		tw.tween_callback(ghost.queue_free)


# ─── Ativa: Ponteiro de Ferro ────────────────────────────────────────────────
func _try_active() -> void:
	if active_cd > 0.0 or state == HeroState.DASHING or state == HeroState.SKILL or state == HeroState.DEAD:
		return
	_cancel_attack()
	var lvl: int = int(RunData.kit_levels["active"])
	active_cd = get_active_cooldown_max()
	_skill_dir = Vector2.from_angle(facing_angle)
	_skill_time = 0.2
	state = HeroState.SKILL
	var width: float = 26.0 if lvl < 3 else 38.0
	var dmg_mult: float = [1.0, 1.5, 2.0][clampi(lvl - 1, 0, 2)]
	var dmg: float = (16.0 + RunData.get_attribute("DEX") * 2.0 + RunData.get_attribute("FOR") * 0.8) * dmg_mult * RunData.get_forge_damage_mult()
	var targets: Array = Combat.enemies_in_line(get_tree(), global_position, _skill_dir, ACTIVE_LENGTH, width)
	SlashFX.spawn(get_parent(), global_position + ATTACK_ORIGIN, "thrust", facing_angle, 0.0, ACTIVE_LENGTH, Color(1.0, 0.45, 0.3))
	AudioManager.play("active", 0.8)
	for e in targets:
		e.apply_vulnerable(4.0)
		e.take_hit(dmg, {"knockback": _skill_dir * 240.0, "color": Color(1.0, 0.5, 0.4)})
	if not targets.is_empty():
		_dealt_since_switch = true
		add_shake(4.0)


# ─── Troca de arma e Passiva ─────────────────────────────────────────────────
func _try_switch(slot: int) -> void:
	if _switch_cd > 0.0 or state == HeroState.DEAD:
		return
	if RunData.switch_weapon(slot):
		_switch_cd = SWITCH_COOLDOWN


func _try_switch_cycle(direction: int) -> void:
	if _switch_cd > 0.0 or state == HeroState.DEAD:
		return
	if RunData.cycle_weapon(direction):
		_switch_cd = SWITCH_COOLDOWN


func _on_weapon_switched(_from_slot: int, _to_slot: int) -> void:
	# Troca sempre reinicia o combo e cancela golpes pendentes da arma anterior
	_combo.cancel(true)
	_atk_move = null
	# Maestria de Troca: próximo ataque crítico e com empurrão ampliado (escala com FOR)
	var lvl: int = int(RunData.kit_levels["passive"])
	RunData.set_attack_flag("guaranteed_crit", true)
	RunData.set_attack_flag("knockback_multiplier", 1.5 + RunData.get_attribute("FOR") * 0.05 + (lvl - 1) * 0.4)
	# Carga da ultimate só se houve dano válido desde a última troca (sem farm parado)
	if _dealt_since_switch and not _ult_active:
		var bonus: float = 1.5 if lvl >= 2 else 1.0
		_add_ult_charge(ULT_CHARGE_PER_SWITCH * bonus)
	_dealt_since_switch = false
	AudioManager.play("switch", 0.6)
	_update_weapon_visual()


func _on_weapon_equipped(slot: int, _weapon: WeaponData) -> void:
	if slot == RunData.active_slot:
		_update_weapon_visual()


func _update_weapon_visual() -> void:
	if _weapon_sprite == null:
		return
	var weapon: WeaponData = RunData.get_active_weapon()
	if weapon == null or not combat_enabled:
		_weapon_sprite.visible = false
		return
	var tex: Texture2D = weapon.sprite
	if tex == null:
		tex = load(SPRITE_DIR + String(WEAPON_TEX.get(int(weapon.weapon_type), "weapon_sword")) + ".png")
	_weapon_sprite.texture = tex
	_weapon_sprite.visible = tex != null
	if tex != null:
		# Empunhadura (lado esquerdo da imagem) no pivô da mão
		_weapon_sprite.offset = Vector2(tex.get_width() * 0.5 - 8.0, 0) + weapon.hand_offset


# ─── Ultimate: Desafiando a Morte ────────────────────────────────────────────
func _add_ult_charge(amount: float) -> void:
	RunData.ultimate_charge = clampf(RunData.ultimate_charge + amount, 0.0, 100.0)
	EventBus.emit_signal("ultimate_charge_changed", RunData.ultimate_charge)


func _on_enemy_killed(_enemy: Node) -> void:
	if combat_enabled and not _ult_active:
		_add_ult_charge(ULT_CHARGE_PER_KILL)


func _try_ultimate() -> void:
	if _ult_active or RunData.ultimate_charge < 100.0 or state == HeroState.DEAD:
		return
	_ult_active = true
	_ult_time = ULT_DURATION
	RunData.ultimate_charge = 0.0
	EventBus.emit_signal("ultimate_charge_changed", 0.0)
	_set_body_texture(_tex_ult)
	AudioManager.play("ultimate", 0.9, 0.0)
	add_shake(10.0)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -40), Color(1.0, 0.45, 0.2), 140.0, 24, true, 0.6)
	EventBus.emit_signal("ultimate_activated")
	EventBus.emit_signal("hint_requested", "DESAFIANDO A MORTE — imortal e seus golpes curam!", 2.0)


func _end_ultimate() -> void:
	_ult_active = false
	_ult_time = 0.0
	_set_body_texture(_tex_default)
	EventBus.emit_signal("ultimate_deactivated")


# ─── Vida ────────────────────────────────────────────────────────────────────
func take_damage(amount: int, source: Node = null) -> void:
	if state == HeroState.DEAD or not combat_enabled:
		return
	if _iframes > 0.0 or state == HeroState.DASHING:
		return
	if _ult_active:
		RunData.hp = maxf(1.0, RunData.hp - amount)
	else:
		RunData.hp -= amount
	_iframes = HIT_IFRAMES
	_hurt_flash = 0.12
	add_shake(6.0)
	AudioManager.play("hero_hurt", 0.8)
	FloatText.spawn(get_parent(), global_position + Vector2(0, -100), "-%d" % amount, Color(1.0, 0.35, 0.35), 20)
	EventBus.emit_signal("hero_damaged", amount, source)
	EventBus.emit_signal("hero_hp_changed", int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp)
	if RunData.hp <= 0.0:
		_die()


func heal(amount: float, show_text: bool = true) -> void:
	if state == HeroState.DEAD:
		return
	var before: float = RunData.hp
	RunData.hp = minf(RunData.hp + amount, RunData.max_hp)
	var gained: int = int(round(RunData.hp - before))
	if gained > 0:
		if show_text:
			FloatText.spawn(get_parent(), global_position + Vector2(0, -100), "+%d" % gained, Color(0.45, 1.0, 0.55), 20)
		EventBus.emit_signal("hero_healed", gained)
	EventBus.emit_signal("hero_hp_changed", int(ceil(RunData.hp)), RunData.max_hp)


func _die() -> void:
	RunData.hp = 0.0
	state = HeroState.DEAD
	_cancel_attack()
	if _ult_active:
		_end_ultimate()
	_weapon_sprite.visible = false
	var tw: Tween = create_tween()
	tw.tween_property(_body_pivot, "rotation", PI * 0.5 * (-1.0 if _sprite.flip_h else 1.0), 0.4)
	tw.parallel().tween_property(_sprite, "modulate", Color(0.6, 0.3, 0.3, 0.8), 0.4)
	EventBus.emit_signal("hero_died")


func add_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)
