# scripts/heroes/hero_base.gd
# Base reutilizável para heróis jogáveis 2D/2.5D:
# câmera + shake/zoom, mira (mouse + analógico direito), movimento/recuo, rig, i-frames, esquiva, dano e cura.
class_name HeroBase
extends CharacterBody2D

@export var move_speed: float = 235.0
@export var combat_enabled: bool = true

const HIT_IFRAMES: float = 0.5
const BACKPEDAL_SPEED_MULT: float = 0.65
# Corrida (segurar Shift): rápida, mas limitada pela estamina
const SPRINT_SPEED_MULT: float = 1.5
const STAMINA_MAX: float = 100.0
const STAMINA_DRAIN: float = 26.0          # por segundo: ~3,8 s de corrida com a barra cheia
const STAMINA_REGEN: float = 24.0
const STAMINA_REGEN_DELAY: float = 0.6
const STAMINA_RECOVER_FRAC: float = 0.30   # esgotado, só volta a correr depois de recuperar isto
const ATTACK_ORIGIN: Vector2 = Vector2(0, -34)

enum HeroState {IDLE, MOVING, DASHING, ATTACKING, SKILL, DEAD}

var state: HeroState = HeroState.IDLE
var facing_angle: float = 0.0
var current_interactable: Node = null
var input_locked: bool = false
var aim_locked: bool = false
var is_backpedaling: bool = false
var stamina: float = STAMINA_MAX
var stamina_exhausted: bool = false
var is_sprinting: bool = false
var _sprint_dir: Vector2 = Vector2.DOWN
var _stamina_delay: float = 0.0

var shield_hp: float = 0.0
var max_shield_hp: float = 0.0
var _shield_timer: float = 0.0

var _iframes: float = 0.0
var _move_vel: Vector2 = Vector2.ZERO
var _impulse: Vector2 = Vector2.ZERO
var _shake: float = 0.0
var _shake_t: float = 0.0
var _cam_kick: Vector2 = Vector2.ZERO
var _cam_lookahead: Vector2 = Vector2.ZERO
var _zoom_punch: float = 0.0
var _base_zoom: Vector2 = Vector2.ONE
var _facing_dir: String = "down"
var _facing_left: bool = false

# Rig de animação e nós comuns
var _rig: CharacterRig2D
var _anim_profile: CharacterAnimProfile
var _body_pivot: Node2D
var _sprite: AnimatedSprite2D
var _mat: ShaderMaterial = null
var _shadow: Sprite2D
var _camera: Camera2D
var _light: PointLight2D
var _combo: ComboSystem


func _init_common_nodes(body_radius: float = 14.0) -> void:
	move_speed = AzlanBalance.get_f("movement", "move_speed", 172.0)
	add_to_group("hero")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	col.shape = circle
	add_child(col)

	_camera = Camera2D.new()
	_camera.position = Vector2(0, -40)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = AzlanBalance.get_f("combat", "camera_smoothing", 6.2)
	add_child(_camera)
	_camera.make_current()
	_base_zoom = _camera.zoom

	_light = LightUtil.make_light(Color(1.0, 0.85, 0.65), 1.0, 2.9, true)
	_light.position = Vector2(0, -40)
	_light.visible = false
	add_child(_light)

	_combo = ComboSystem.new()
	add_child(_combo)

	var stamina_bar := StaminaBar.new()
	stamina_bar.hero = self
	add_child(stamina_bar)

	EventBus.screen_shake_requested.connect(add_shake)


func _bind_rig_aliases() -> void:
	if _rig == null:
		return
	_shadow = _rig.shadow
	_body_pivot = _rig.body_pivot
	_sprite = _rig.sprite
	_mat = _rig.entity_material


func _update_direction_25d(vec: Vector2, allow_mirror_vertical: bool = false, force_instant: bool = false) -> void:
	if _rig != null:
		_rig.update_direction(vec, allow_mirror_vertical, force_instant)
		_facing_dir = _rig.facing_dir
		_facing_left = _rig.facing_left


# ─── Configuração externa ────────────────────────────────────────────────────
func set_camera_limits(rect: Rect2) -> void:
	if _camera == null:
		return
	_camera.limit_left = int(rect.position.x)
	_camera.limit_top = int(rect.position.y)
	_camera.limit_right = int(rect.end.x)
	_camera.limit_bottom = int(rect.end.y)


func set_light_enabled(enabled: bool) -> void:
	if _light != null:
		_light.visible = enabled


func snap_camera() -> void:
	if _camera != null:
		_camera.reset_smoothing()
	_cam_lookahead = Vector2.ZERO


func is_dead() -> bool:
	return state == HeroState.DEAD


func is_invulnerable() -> bool:
	return state == HeroState.DEAD or _iframes > 0.0 or state == HeroState.DASHING


func is_ultimate_active() -> bool:
	return false


# ─── Corrida e estamina ──────────────────────────────────────────────────────
# Chamado uma vez por quadro de física no _tick_timers de cada herói.
func _update_sprint(delta: float) -> void:
	var move_in: Vector2 = Vector2.ZERO
	if not input_locked and state in [HeroState.IDLE, HeroState.MOVING] and not (_combo != null and _combo.is_attacking()):
		move_in = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	is_sprinting = move_in.length() > 0.1 and Input.is_action_pressed("sprint") and not stamina_exhausted
	if is_sprinting:
		_sprint_dir = move_in.normalized()
		_stamina_delay = STAMINA_REGEN_DELAY
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		if stamina <= 0.0:
			stamina_exhausted = true
			is_sprinting = false
		return
	_stamina_delay = maxf(0.0, _stamina_delay - delta)
	if _stamina_delay <= 0.0:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
	if stamina_exhausted and stamina >= STAMINA_MAX * STAMINA_RECOVER_FRAC:
		stamina_exhausted = false


func get_sprint_mult() -> float:
	return SPRINT_SPEED_MULT if is_sprinting else 1.0


func get_stamina_frac() -> float:
	return clampf(stamina / STAMINA_MAX, 0.0, 1.0)


# Correndo, o corpo olha para onde vai; andando em combate, olha para a mira.
func _loco_facing_vec() -> Vector2:
	return _sprint_dir if is_sprinting else Vector2.from_angle(facing_angle)


func _loco_verb(moving: bool) -> String:
	if not moving:
		return "idle_"
	if is_sprinting:
		return "run_"
	return "walkback_" if is_backpedaling else "walk_"


func _loco_ref_speed() -> float:
	return maxf(move_speed * (BACKPEDAL_SPEED_MULT if is_backpedaling else get_sprint_mult()), 1.0)


# ─── Mira, interação e câmera ────────────────────────────────────────────────
func _update_aim() -> void:
	if input_locked or aim_locked:
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.28:
		facing_angle = stick.angle()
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


func add_shield(amount: float, max_cap: float = 45.0, duration: float = 7.0) -> void:
	shield_hp = minf(shield_hp + amount, max_cap)
	max_shield_hp = maxf(max_shield_hp, shield_hp)
	_shield_timer = maxf(_shield_timer, duration)


func get_shield_hp() -> float:
	return shield_hp


func _on_damage_received(_raw_amount: float, _source: String = "") -> void:
	pass


func _update_camera(delta: float) -> void:
	if _shield_timer > 0.0:
		_shield_timer -= delta
		if _shield_timer <= 0.0:
			shield_hp = 0.0
			max_shield_hp = 0.0
	if _camera == null:
		return
	var shake_mult: float = 1.0 if bool(SaveManager.get_setting("screen_shake")) else 0.0
	var si: Variant = SaveManager.get_setting("shake_intensity")
	if si != null:
		shake_mult = clampf(float(si), 0.0, 1.0)
	_shake_t += delta
	var off: Vector2 = Vector2.ZERO
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 30.0)
		if shake_mult > 0.01:
			var n := Vector2(sin(_shake_t * 61.0) + 0.5 * sin(_shake_t * 23.0 + 1.3), cos(_shake_t * 57.0) + 0.5 * cos(_shake_t * 17.0 + 0.7)) / 1.5
			off += n * _shake * shake_mult
	_cam_kick = _cam_kick.lerp(Vector2.ZERO, 1.0 - exp(-14.0 * delta))
	_zoom_punch = lerpf(_zoom_punch, 0.0, 1.0 - exp(-9.0 * delta))
	if shake_mult > 0.01:
		off += _cam_kick * shake_mult
	var la_set: Variant = SaveManager.get_setting("camera_lookahead")
	var la_on: bool = bool(la_set) if la_set != null else true
	if la_on and combat_enabled and not input_locked and state != HeroState.DEAD:
		var target_la := Vector2.ZERO
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.28:
			target_la = stick.normalized() * 34.0
		else:
			var to_m: Vector2 = get_global_mouse_position() - (global_position + ATTACK_ORIGIN)
			if to_m.length() > 40.0:
				target_la = (to_m * 0.085).limit_length(42.0)
		_cam_lookahead = _cam_lookahead.lerp(target_la, 1.0 - exp(-6.0 * delta))
	else:
		_cam_lookahead = _cam_lookahead.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	off += _cam_lookahead
	_camera.offset = off
	_camera.zoom = _base_zoom * (1.0 + _zoom_punch * shake_mult)


func kick_camera(v: Vector2) -> void:
	_cam_kick += v


func punch_zoom(amount: float) -> void:
	_zoom_punch = maxf(_zoom_punch, amount)


func add_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


# ─── Vida, Esquiva e Morte ───────────────────────────────────────────────────
func take_damage(amount: int, source: Node = null) -> void:
	if state == HeroState.DEAD or not combat_enabled:
		return
	if is_invulnerable():
		return
	if not is_ultimate_active() and randf() < RunData.get_evasion_chance():
		_iframes = maxf(_iframes, 0.25)
		AudioManager.play("dodge", 0.75, 0.1)
		if _rig != null:
			_rig.impulse_squash(Vector2(0.86, 1.14))
		if get_parent() != null:
			FloatText.spawn(get_parent(), global_position + Vector2(0, -102), "ESQUIVA!", Color(0.65, 0.92, 1.0), 18)
		if RunData.has_attr_infusion("phantom_guard"):
			heal(8.0)
			RunData.set_attack_flag("guaranteed_crit", true)
		EventBus.emit_signal("hero_dodged")
		return
	amount = maxi(1, int(round(float(amount) * RunData.get_enemy_damage_mult() * RunData.get_damage_reduction_mult())))
	var eff_amount: float = float(amount)
	var source_tag: String = source.name if is_instance_valid(source) else "enemy"
	_on_damage_received(eff_amount, source_tag)
	if shield_hp > 0.0:
		var absorbed: float = minf(shield_hp, eff_amount)
		shield_hp -= absorbed
		eff_amount -= absorbed
		AudioManager.play_at("shield_block", global_position, 0.78, 0.08)
		if get_parent() != null:
			FloatText.spawn(get_parent(), global_position + Vector2(0, -40), "-%d ESC" % int(round(absorbed)), Color(1.0, 0.88, 0.36))
	if eff_amount <= 0.0:
		return
	amount = int(round(eff_amount))
	_apply_damage_to_hp(amount)
	_iframes = HIT_IFRAMES
	var away: Vector2 = Vector2.from_angle(randf() * TAU)
	if is_instance_valid(source) and source is Node2D:
		away = (global_position - (source as Node2D).global_position).normalized()
	if _rig != null:
		_rig.trigger_hit_flash(Color(1.0, 0.3, 0.28, 1.0), 0.16)
		_rig.trigger_white_flash(0.045)
		_rig.impulse_recoil(away * 8.5)
		_rig.impulse_lean(away.x * 0.14)
		_rig.impulse_squash(Vector2(0.86, 1.12))
		_rig.trigger_shudder(3.2, 0.12, away)
	kick_camera(away * 4.0)
	GameManager.hitstop(0.04, 0.12)
	add_shake(6.0)
	AudioManager.play("hero_hurt", 0.8)
	FloatText.spawn(get_parent(), global_position + Vector2(0, -100), "-%d" % amount, Color(1.0, 0.35, 0.35), 20)
	EventBus.emit_signal("hero_damaged", amount, source)
	EventBus.emit_signal("hero_hp_changed", int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp)
	if RunData.hp <= 0.0:
		_die()


func _apply_damage_to_hp(amount: int) -> void:
	if is_ultimate_active():
		RunData.hp = maxf(1.0, RunData.hp - amount)
	else:
		RunData.hp -= amount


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


func _on_before_die() -> void:
	pass


func _die() -> void:
	RunData.hp = 0.0
	state = HeroState.DEAD
	_on_before_die()
	GameManager.hitstop(0.09, 0.05)
	add_shake(10.0)
	var side: float = -1.0 if (_sprite != null and _sprite.flip_h) else 1.0
	if _rig != null:
		_rig.play_death_fall(side, get_parent(), global_position, Color(0.75, 0.72, 0.68, 0.7), func(): add_shake(5.0))
	EventBus.emit_signal("hero_died")
