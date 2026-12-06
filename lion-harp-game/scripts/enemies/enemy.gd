# scripts/enemies/enemy.gd
# Inimigo genérico da horda 2D: perseguidor, corredor, atirador e elite.
# Comportamento e números vêm de TYPES; o visual usa CharacterRig2D + CharacterAnimProfile.
class_name Enemy
extends CharacterBody2D

const SPRITE_DIR: String = "res://assets/sprites/game2d/"

static var _tex_cache: Dictionary = {}

const TYPES: Dictionary = {
	"common": {"name": "Zumbi", "hp": 24.0, "speed": 72.0, "damage": 8, "xp": 1, "tex": "zombie_common", "scale": 0.42, "radius": 16.0, "tint": Color(1, 1, 1)},
	"runner": {"name": "Esqueleto Ágil", "hp": 14.0, "speed": 128.0, "damage": 6, "xp": 1, "tex": "zombie_runner", "scale": 0.38, "radius": 14.0, "tint": Color(0.92, 1.0, 0.85)},
	"ranged": {"name": "Arauto Sombrio", "hp": 18.0, "speed": 64.0, "damage": 7, "xp": 2, "tex": "zombie_common", "scale": 0.42, "radius": 16.0, "tint": Color(0.62, 0.82, 1.35), "ranged": true},
	"shielded": {"name": "Guarda Couraçado", "hp": 72.0, "speed": 62.0, "damage": 11, "xp": 4, "tex": "zombie_elite", "scale": 0.48, "radius": 19.0, "tint": Color(0.72, 0.88, 1.18), "shielded": true},
	"charger": {"name": "Bruto Investidor", "hp": 54.0, "speed": 78.0, "damage": 14, "xp": 3, "tex": "zombie_common", "scale": 0.50, "radius": 18.0, "tint": Color(1.25, 0.72, 0.58), "charger": true},
	"elite": {"name": "Zumbi Couraçado", "hp": 160.0, "speed": 58.0, "damage": 15, "xp": 8, "tex": "zombie_elite", "scale": 0.55, "radius": 22.0, "tint": Color(1, 1, 1), "elite": true},
	"boss": {"name": "Zumbi Elite", "hp": 2200.0, "speed": 70.0, "damage": 20, "xp": 40, "tex": "boss_zombie_elite", "scale": 0.95, "radius": 34.0, "tint": Color(1, 1, 1), "elite": true},
	"armored_knight": {"name": "Cavaleiro Couraçado", "hp": 3400.0, "speed": 66.0, "damage": 24, "xp": 60, "tex": "boss_zombie_elite", "scale": 1.05, "radius": 36.0, "tint": Color(0.78, 0.90, 1.20), "elite": true},
	"plague_lord": {"name": "Lorde da Peste", "hp": 4800.0, "speed": 74.0, "damage": 26, "xp": 90, "tex": "boss_zombie_elite", "scale": 1.12, "radius": 38.0, "tint": Color(0.74, 1.18, 0.68), "elite": true},
	"summoner": {"name": "Necromante", "hp": 46.0, "speed": 54.0, "damage": 9, "xp": 5, "tex": "zombie_summoner", "scale": 0.48, "radius": 17.0, "tint": Color(1, 1, 1), "summoner": true},
	"bomber": {"name": "Esporo Explosivo", "hp": 26.0, "speed": 112.0, "damage": 14, "xp": 3, "tex": "zombie_bomber", "scale": 0.44, "radius": 16.0, "tint": Color(1, 1, 1), "bomber": true},
}

const CONTACT_COOLDOWN: float = 0.8
const RANGED_MIN: float = 210.0
const RANGED_MAX: float = 330.0
const SHOT_INTERVAL: float = 2.6
const SHOT_SPEED: float = 230.0
const SHOT_WINDUP: float = 0.22

# ─── Estado público ──────────────────────────────────────────────────────────
var type_id: String = "common"
var display_name: String = ""
var max_hp: float = 24.0
var hp: float = 24.0
var move_speed: float = 72.0
var contact_damage: int = 8
var xp_value: int = 1
var radius: float = 16.0
var is_elite: bool = false
var is_ranged: bool = false
var is_shielded: bool = false
var is_charger: bool = false
var is_summoner: bool = false
var is_bomber: bool = false
var dead: bool = false
var knockback_resist: float = 1.0

# ─── Estado interno ──────────────────────────────────────────────────────────
var _target: Node2D = null
var _rig: CharacterRig2D
var _anim_profile: CharacterAnimProfile
var _sprite: AnimatedSprite2D
var _mat: ShaderMaterial = null
var _tint: Color = Color.WHITE
var _scale: float = 0.42
var _tex_name: String = ""
var _desired: Vector2 = Vector2.ZERO
var _knock: Vector2 = Vector2.ZERO
var _sep: Vector2 = Vector2.ZERO
var _facing_vec: Vector2 = Vector2.RIGHT
var _contact_cd: float = 0.0
var _shot_cd: float = 0.0
var _windup_t: float = 0.0
var _windup_dir: Vector2 = Vector2.RIGHT
var _melee_windup_t: float = 0.0
var _melee_dir: Vector2 = Vector2.RIGHT
var _charger_cd: float = 2.5
var _charger_windup_t: float = 0.0
var _charger_run_t: float = 0.0
var _charger_dir: Vector2 = Vector2.RIGHT
var _charger_hit: bool = false
var _summon_cd: float = 3.0
var _summon_windup: float = 0.0
var _bomber_fuse: float = 0.0
var _detonated: bool = false
var _steer_dir: Vector2 = Vector2.ZERO
var _frame_offset: int = 0
var _bob_t: float = 0.0
var _height: float = 80.0
var _was_drawing_status: bool = false
var _embers: CPUParticles2D = null

# Status
var _burn_time: float = 0.0
var _burn_damage: float = 0.0
var _burn_tick: float = 0.0
var _vuln_time: float = 0.0
var _plasma_time: float = 0.0
var _chill_time: float = 0.0
var _chill_mult: float = 1.0
var _poison_time: float = 0.0
var _poison_dmg: float = 0.0
var _poison_tick: float = 0.0
var _poison_amp: float = 0.0
var _stun_time: float = 0.0
var _frost_mark_time: float = 0.0
var _acid_mark_time: float = 0.0


func setup(p_type: String, hp_scale: float, target: Node2D) -> void:
	type_id = p_type
	var cfg: Dictionary = TYPES.get(p_type, TYPES["common"])
	display_name = cfg["name"]
	max_hp = float(cfg["hp"]) * hp_scale
	hp = max_hp
	move_speed = float(cfg["speed"]) * randf_range(0.92, 1.08)
	contact_damage = int(cfg["damage"])
	xp_value = int(cfg["xp"])
	radius = float(cfg["radius"])
	_tex_name = cfg["tex"]
	_scale = float(cfg["scale"])
	_tint = cfg["tint"]
	is_elite = bool(cfg.get("elite", false))
	is_ranged = bool(cfg.get("ranged", false))
	is_shielded = bool(cfg.get("shielded", false))
	is_charger = bool(cfg.get("charger", false))
	is_summoner = bool(cfg.get("summoner", false))
	is_bomber = bool(cfg.get("bomber", false))
	knockback_resist = 0.35 if (is_elite or is_shielded) else 1.0
	_target = target
	_shot_cd = randf_range(1.0, SHOT_INTERVAL)
	_charger_cd = randf_range(2.2, 4.0)


static func _build_anim_profile(p_type: String, p_scale: float, p_radius: float) -> CharacterAnimProfile:
	var p := CharacterAnimProfile.new()
	p.sprite_scale = p_scale
	p.shadow_radius = p_radius * 1.25
	p.shadow_alpha = 0.45
	p.default_cols = 1
	p.direction_mode = "1dir_flip"
	match p_type:
		"runner":
			p.walk_bob_amp = 4.2
			p.walk_lean_amp = 0.14
			p.idle_breath_amp = 0.024
			p.idle_breath_speed = 4.2
			p.idle_sway_px = 1.1
			p.walk_sway_px = 1.6
			p.spring_stiffness = 300.0
			p.spring_damping = 20.0
		"ranged":
			p.walk_bob_amp = 3.2
			p.walk_lean_amp = 0.06
			p.idle_breath_amp = 0.026
			p.idle_breath_speed = 3.0
			p.idle_sway_px = 1.4
			p.walk_sway_px = 1.5
			p.spring_stiffness = 230.0
			p.spring_damping = 20.0
		"elite", "boss", "armored_knight", "plague_lord":
			p.walk_bob_amp = 2.2
			p.walk_lean_amp = 0.05
			p.idle_breath_amp = 0.018
			p.idle_breath_speed = 2.2
			p.idle_sway_px = 0.7
			p.walk_sway_px = 0.85
			p.spring_stiffness = 210.0
			p.spring_damping = 23.0
		"shielded":
			p.walk_bob_amp = 2.0
			p.walk_lean_amp = 0.04
			p.idle_breath_amp = 0.016
			p.idle_breath_speed = 2.4
			p.idle_sway_px = 0.6
			p.walk_sway_px = 0.75
			p.spring_stiffness = 220.0
			p.spring_damping = 24.0
		"charger":
			p.walk_bob_amp = 3.4
			p.walk_lean_amp = 0.11
			p.idle_breath_amp = 0.022
			p.idle_breath_speed = 3.2
			p.idle_sway_px = 1.0
			p.walk_sway_px = 1.3
			p.spring_stiffness = 265.0
			p.spring_damping = 20.0
		_:
			p.walk_bob_amp = 2.6
			p.walk_lean_amp = 0.08
			p.idle_breath_amp = 0.02
			p.idle_breath_speed = 2.6
			p.idle_sway_px = 0.9
			p.walk_sway_px = 1.1
			p.spring_stiffness = 240.0
			p.spring_damping = 21.0
	return p


func _ready() -> void:
	add_to_group("enemy")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 4
	collision_mask = 1
	var shape := CircleShape2D.new()
	shape.radius = radius * 0.8
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)

	if not _tex_cache.has(_tex_name):
		_tex_cache[_tex_name] = load(SPRITE_DIR + _tex_name + ".png")
	var tex: Texture2D = _tex_cache[_tex_name]
	if tex != null:
		_height = tex.get_height() * _scale

	_anim_profile = _build_anim_profile(type_id, _scale, radius)
	_rig = CharacterRig2D.new()
	add_child(_rig)
	_rig.setup(_anim_profile)
	var walk_path := SPRITE_DIR + "enemies/" + _tex_name + "_walk.png"
	var atk_path := SPRITE_DIR + "enemies/" + _tex_name + "_attack.png"
	_rig.add_single_anim("walk", walk_path, 7.5 if (type_id == "runner" or type_id == "charger") else 6.0, true, "", 4, tex)
	_rig.add_single_anim("attack", atk_path, 10.0, false, "", 4, tex)
	_sprite = _rig.sprite
	_mat = _rig.entity_material
	if _sprite != null:
		var sf: SpriteFrames = _sprite.sprite_frames
		if sf != null and sf.has_animation("walk") and sf.get_frame_count("walk") > 0:
			if not sf.has_animation("idle"):
				sf.add_animation("idle")
			else:
				sf.clear("idle")
			sf.set_animation_speed("idle", 1.0)
			sf.set_animation_loop("idle", true)
			sf.add_frame("idle", sf.get_frame_texture("walk", 0))
		else:
			_rig.add_static_sprite("idle", tex)
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation("idle"):
		_sprite.play("idle")
		_rig.sync_frame_anchor()
	if _mat != null:
		_mat.set_shader_parameter("tint_color", _tint)
		if is_elite and not (self is BossZombieElite):
			_mat.set_shader_parameter("outline_width", 1.5)
			_mat.set_shader_parameter("outline_color", Color(1.0, 0.72, 0.25, 0.95))
	_frame_offset = randi() % 4
	_bob_t = randf() * TAU


func set_target(target: Node2D) -> void:
	_target = target


# ─── Loop ────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if dead:
		return
	_update_status(delta)
	if dead:
		return
	if _stun_time > 0.0:
		_desired = Vector2.ZERO
	elif _target != null and is_instance_valid(_target):
		_think(delta)
	else:
		_desired = Vector2.ZERO
	if (Engine.get_physics_frames() + _frame_offset) % 4 == 0:
		_sep = _compute_separation()
	velocity = _desired + _sep + _knock
	move_and_slide()
	_knock = _knock.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	if _stun_time <= 0.0:
		_contact_damage_check(delta)
	_animate(delta)


func _think(delta: float) -> void:
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir: Vector2 = to_target / maxf(dist, 0.001)
	var eff_speed: float = move_speed * _chill_mult
	if _melee_windup_t <= 0.0 and _charger_windup_t <= 0.0 and _charger_run_t <= 0.0:
		_facing_vec = dir
	var target_stealth: bool = _target != null and is_instance_valid(_target) and _target.has_method("is_stealthed") and bool(_target.call("is_stealthed"))
	if target_stealth and _charger_run_t <= 0.0:
		_melee_windup_t = 0.0
		_windup_t = 0.0
		_charger_windup_t = 0.0
		_desired = dir.orthogonal() * eff_speed * 0.30
		return
	if is_ranged:
		if _windup_t > 0.0:
			_desired = Vector2.ZERO
			_windup_t -= delta
			if _windup_t <= 0.0:
				_fire_projectile(_windup_dir)
			return
		if dist < RANGED_MIN:
			_desired = _steer_around_obstacles(-dir) * eff_speed
		elif dist > RANGED_MAX:
			_desired = _steer_around_obstacles(dir) * eff_speed
		else:
			_desired = dir.orthogonal() * eff_speed * 0.35
		_shot_cd -= delta
		if _shot_cd <= 0.0 and dist < RANGED_MAX + 160.0:
			_shot_cd = SHOT_INTERVAL * randf_range(0.85, 1.15)
			_start_shot_windup(dir)
	elif is_charger:
		if _charger_windup_t > 0.0:
			_desired = Vector2.ZERO
			_charger_windup_t -= delta
			if _charger_windup_t <= 0.0:
				_charger_run_t = 0.55
				_charger_hit = false
				if _rig != null:
					_rig.impulse_squash(Vector2(1.24, 0.80))
					_rig.trigger_smear(_charger_dir, 20.0, 0.45, Color(1.0, 0.42, 0.24, 0.9))
			return
		if _charger_run_t > 0.0:
			_desired = _charger_dir * (450.0 * _chill_mult)
			_charger_run_t -= delta
			if not _charger_hit and global_position.distance_to(_target.global_position) < radius + 24.0:
				_charger_hit = true
				if _target.has_method("take_damage"):
					_target.take_damage(contact_damage, self)
			return
		_charger_cd -= delta
		if _charger_cd <= 0.0 and dist >= 130.0 and dist <= 320.0:
			_charger_cd = 4.2
			_charger_windup_t = 0.65
			_charger_dir = dir
			_facing_vec = dir
			Telegraph.spawn_line(get_parent(), global_position, global_position + dir * 250.0, 44.0, 0.65, Color(1.0, 0.42, 0.2))
			return
		if _melee_windup_t > 0.0:
			_desired = _melee_dir * eff_speed * 0.15
			_melee_windup_t -= delta
			if _melee_windup_t <= 0.0:
				_resolve_melee_attack()
			return
		if dist < radius + 34.0 and _contact_cd <= 0.0:
			_start_melee_windup(dir)
			return
		_desired = _steer_around_obstacles(dir) * eff_speed
	elif is_summoner:
		if _summon_windup > 0.0:
			_desired = Vector2.ZERO
			_summon_windup -= delta
			if _summon_windup <= 0.0:
				_do_summon()
			return
		if dist < 230.0:
			_desired = _steer_around_obstacles(-dir) * eff_speed
		elif dist > 360.0:
			_desired = _steer_around_obstacles(dir) * eff_speed
		else:
			_desired = dir.orthogonal() * eff_speed * 0.35
		_summon_cd -= delta
		if _summon_cd <= 0.0 and get_tree().get_nodes_in_group("enemy").size() < 55:
			_summon_cd = 6.5
			_summon_windup = 0.65
			Telegraph.spawn_circle(get_parent(), global_position, 44.0, 0.65, Color(0.85, 0.35, 1.0))
	elif is_bomber:
		if _bomber_fuse > 0.0:
			_desired = Vector2.ZERO
			_bomber_fuse -= delta
			if _bomber_fuse <= 0.0:
				_detonate_bomber()
				take_hit(9999.0, {})
			return
		if dist <= 72.0:
			_bomber_fuse = 0.45
			Telegraph.spawn_circle(get_parent(), global_position, 88.0, 0.45, Color(1.0, 0.45, 0.18))
			return
		_desired = _steer_around_obstacles(dir) * eff_speed
	else:
		if _melee_windup_t > 0.0:
			_desired = _melee_dir * eff_speed * 0.15
			_melee_windup_t -= delta
			if _melee_windup_t <= 0.0:
				_resolve_melee_attack()
			return
		if dist < radius + 34.0 and _contact_cd <= 0.0:
			_start_melee_windup(dir)
			return
		_desired = _steer_around_obstacles(dir) * eff_speed


func _start_melee_windup(dir: Vector2) -> void:
	var dur: float = 0.48 if is_elite else (0.28 if type_id == "runner" else 0.38)
	_melee_windup_t = dur
	_melee_dir = dir
	_desired = Vector2.ZERO
	if _rig != null:
		_rig.impulse_squash(Vector2(0.84, 1.18))
		_rig.impulse_lean(-dir.x * 0.08)
		_rig.trigger_hit_flash(Color(1.0, 0.52, 0.24, 0.9), dur * 0.7)
	var hit_center: Vector2 = global_position + dir * (radius + 14.0)
	Telegraph.spawn_circle(get_parent(), hit_center, radius + 16.0, dur, Color(1.0, 0.35, 0.18))


func _resolve_melee_attack() -> void:
	_contact_cd = CONTACT_COOLDOWN
	if _rig != null:
		_rig.impulse_squash(Vector2(1.22, 0.80))
		_rig.impulse_recoil(_melee_dir * 6.5)
	if _target == null or not is_instance_valid(_target):
		return
	var hit_center: Vector2 = global_position + _melee_dir * (radius + 14.0)
	var d_center: float = _target.global_position.distance_to(hit_center)
	var d_self: float = _target.global_position.distance_to(global_position)
	if d_center <= radius + 24.0 or d_self <= radius + 22.0:
		if _target.has_method("take_damage"):
			_target.take_damage(contact_damage, self)


func _steer_around_obstacles(goal_dir: Vector2) -> Vector2:
	var frame_n: int = Engine.get_physics_frames() + _frame_offset
	if _target != null and is_instance_valid(_target) and global_position.distance_to(_target.global_position) > 96.0:
		if _steer_dir == Vector2.ZERO or frame_n % 8 == 0:
			var dungeon_nav: Node = get_tree().get_first_node_in_group("dungeon")
			if dungeon_nav != null and dungeon_nav.has_method("get_nav_direction"):
				var nd: Vector2 = dungeon_nav.get_nav_direction(global_position, _target.global_position)
				if nd != Vector2.ZERO:
					_steer_dir = nd
					return _steer_dir
	if _steer_dir == Vector2.ZERO or frame_n % 4 == 0:
		var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
		if dungeon == null or not dungeon.has_method("is_point_blocked"):
			_steer_dir = goal_dir
			return _steer_dir
		if not dungeon.is_point_blocked(global_position + goal_dir * 34.0) and not dungeon.is_point_blocked(global_position + goal_dir * 64.0):
			_steer_dir = goal_dir
			return _steer_dir
		var best_dir: Vector2 = goal_dir
		var best_score: float = -INF
		for deg in [25.0, -25.0, 55.0, -55.0, 90.0, -90.0, 125.0, -125.0]:
			var cand: Vector2 = goal_dir.rotated(deg_to_rad(deg))
			if dungeon.is_point_blocked(global_position + cand * 34.0):
				continue
			var clear_far: float = 0.0 if dungeon.is_point_blocked(global_position + cand * 64.0) else 0.35
			var inertia: float = cand.dot(_steer_dir) * 0.22
			var score: float = cand.dot(goal_dir) + clear_far + inertia
			if score > best_score:
				best_score = score
				best_dir = cand
		_steer_dir = best_dir
	return _steer_dir


static func clear_cache() -> void:
	_tex_cache.clear()


func _start_shot_windup(dir: Vector2) -> void:
	_windup_t = SHOT_WINDUP
	_windup_dir = dir
	if _rig != null:
		_rig.impulse_squash(Vector2(0.84, 1.18))
		_rig.trigger_hit_flash(Color(0.6, 0.88, 1.45, 1.0), SHOT_WINDUP)


func _fire_projectile(dir: Vector2) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var origin: Vector2 = global_position + Vector2(0, -_height * 0.55)
	var aim: Vector2 = ((_target.global_position + Vector2(0, -30)) - origin).normalized()
	if aim == Vector2.ZERO:
		aim = dir
	Projectile.spawn(get_parent(), origin, aim * SHOT_SPEED, contact_damage, "projectile", 9.0)
	AudioManager.play_at("enemy_shot", global_position, 0.6)
	if _rig != null:
		_rig.impulse_squash(Vector2(1.20, 0.82))
		_rig.impulse_recoil(-aim * 5.0)
		_rig.trigger_white_flash(0.08)


func _do_summon() -> void:
	var dungeon: Node = get_tree().get_first_node_in_group("dungeon")
	if dungeon == null or not dungeon.has_method("spawn_enemy"):
		return
	for i in range(2):
		var off: Vector2 = Vector2.RIGHT.rotated(randf() * TAU) * randf_range(28.0, 56.0)
		dungeon.spawn_enemy("runner", global_position + off)
	AudioManager.play_at("portal_open", global_position, 0.65, 0.1)


func _detonate_bomber() -> void:
	if _detonated:
		return
	_detonated = true
	AudioManager.play_at("explosion", global_position, 0.78, 0.08)
	BurstFX.spawn(get_parent(), global_position, Color(1.0, 0.48, 0.20), 88.0, 18, true, 0.42)
	if _target != null and is_instance_valid(_target) and global_position.distance_to(_target.global_position) <= 88.0:
		var invuln: bool = _target.has_method("is_invulnerable") and bool(_target.call("is_invulnerable"))
		if not invuln and _target.has_method("take_damage"):
			_target.take_damage(contact_damage, self)
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == self or not (e is Enemy):
			continue
		var other: Enemy = e
		if other.dead or other._detonated:
			continue
		if global_position.distance_to(other.global_position) <= 88.0:
			other.take_hit(18.0, {})


func _compute_separation() -> Vector2:
	var push: Vector2 = Vector2.ZERO
	var count: int = 0
	for other in get_tree().get_nodes_in_group("enemy"):
		if other == self:
			continue
		var d: Vector2 = global_position - other.global_position
		var min_d: float = radius + other.radius
		var l2: float = d.length_squared()
		if l2 < min_d * min_d and l2 > 0.01:
			var l: float = sqrt(l2)
			push += d / l * (min_d - l)
			count += 1
			if count >= 6:
				break
	return push * 5.0


func _contact_damage_check(delta: float) -> void:
	_contact_cd -= delta
	if _contact_cd > 0.0 or _target == null or not is_instance_valid(_target):
		return
	# Melees usam windup + telegraph; dano por contato só ocorre se sobrepor completamente
	var overlap_r: float = (radius * 0.72) if not is_ranged else (radius + 14.0)
	if global_position.distance_to(_target.global_position) < overlap_r:
		_contact_cd = CONTACT_COOLDOWN
		if _target.has_method("take_damage"):
			_target.take_damage(contact_damage, self)


# Hook sobrescrito pelo BossZombieElite para injetar escala/contorno por fase
func _get_visual_state() -> Dictionary:
	var outline_w: float = 1.5 if ((is_elite or is_shielded) and not (self is BossZombieElite)) else 0.0
	var outline_col := Color(0.55, 0.85, 1.0, 0.95) if is_shielded else Color(1.0, 0.72, 0.25, 0.95)
	var rim_col := Color(1.0, 0.5, 0.2, 0.35 if _burn_time > 0.0 else 0.0)
	if _stun_time > 0.0:
		outline_w = 2.0
		outline_col = Color(0.45, 0.95, 1.0, 1.0)
		rim_col = Color(0.55, 0.96, 1.0, 0.55)
	elif _plasma_time > 0.0:
		outline_w = 1.8
		outline_col = Color(0.88, 0.38, 1.0, 0.95)
		rim_col = Color(0.9, 0.45, 1.0, 0.35 + 0.15 * sin(_bob_t * 3.0))
	elif _acid_mark_time > 0.0:
		outline_w = 1.6
		outline_col = Color(0.58, 0.96, 0.26, 0.95)
		rim_col = Color(0.55, 0.95, 0.25, 0.35)
	elif _frost_mark_time > 0.0 or _chill_time > 0.0:
		rim_col = Color(0.45, 0.88, 1.0, 0.35)
	return {
		"extra_scale": Vector2.ONE,
		"outline_w": outline_w,
		"outline_col": outline_col,
		"rim_col": rim_col,
		"action_active": _windup_t > 0.0 or _melee_windup_t > 0.0 or _charger_windup_t > 0.0,
	}


func _animate(delta: float) -> void:
	_bob_t += delta * (6.0 + move_speed * 0.03)
	var moving: bool = velocity.length() > 5.0 and _stun_time <= 0.0
	var desired_anim: String = "idle"
	if _melee_windup_t > 0.0 or _windup_t > 0.0 or _charger_windup_t > 0.0 or _charger_run_t > 0.0:
		desired_anim = "attack"
	elif velocity.length() > 12.0:
		desired_anim = "walk"
	if _rig != null:
		if _target != null and is_instance_valid(_target) and _stun_time <= 0.0:
			_rig.update_direction(_target.global_position - global_position, false, false)
		var vs: Dictionary = _get_visual_state()
		var action_active: bool = bool(vs.get("action_active", false))
		_rig.set_locomotion(desired_anim, 1.0, moving, false, velocity, maxf(move_speed, 1.0), 1.0, -1)
		if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(desired_anim):
			if _sprite.animation != desired_anim or (desired_anim == "attack" and not _sprite.is_playing()):
				_sprite.play(desired_anim)
			_rig.sync_frame_anchor()
		var c: Color = _tint
		if _stun_time > 0.0:
			c = Color(0.75, 1.18, 1.38)
		elif _poison_time > 0.0 and int(_bob_t * 2.0) % 2 == 0:
			c = Color(0.75, 1.32, 0.65)
		elif _burn_time > 0.0 and int(_bob_t * 2.0) % 2 == 0:
			c = Color(1.5, 0.8, 0.45)
		elif _chill_time > 0.0:
			c = c.lerp(Color(0.68, 0.94, 1.25), 0.5)
		var flashes_on: bool = bool(SaveManager.get_setting("flashes"))
		_rig.tick(
			delta,
			moving,
			action_active,
			vs.get("extra_scale", Vector2.ONE),
			c,
			float(vs.get("outline_w", 0.0)),
			vs.get("outline_col", Color.WHITE),
			vs.get("rim_col", Color(1, 1, 1, 0)),
			flashes_on,
			1.0
		)
	var needs_draw: bool = _plasma_time > 0.0 or _vuln_time > 0.0 or _frost_mark_time > 0.0 or _acid_mark_time > 0.0 or _stun_time > 0.0 or _front_shield_mult() < 1.0 or (hp < max_hp and not (self is BossZombieElite))
	if needs_draw or _was_drawing_status:
		_was_drawing_status = needs_draw
		queue_redraw()


# ─── Dano e status ───────────────────────────────────────────────────────────
func _front_shield_mult() -> float:
	return 0.40 if is_shielded else 1.0


func get_damage_taken_mult() -> float:
	return (1.3 if _vuln_time > 0.0 else 1.0) * (1.0 + _poison_amp)


func take_hit(amount: float, info: Dictionary = {}) -> float:
	if dead:
		return 0.0
	var dmg: float = amount * get_damage_taken_mult()
	var kb: Vector2 = info.get("knockback", Vector2.ZERO)
	var blocked: bool = false
	var shield_m: float = _front_shield_mult()
	var silent_hit_sfx: bool = bool(info.get("silent_hit_sfx", false))
	if shield_m < 1.0 and info.has("knockback") and kb.length() > 1.0:
		if (-kb.normalized()).dot(_facing_vec) > 0.25:
			dmg *= shield_m
			blocked = true
			AudioManager.play_at("shield_block", global_position, 0.72, 0.08)
	elif not silent_hit_sfx and info.has("knockback") and amount >= 24.0:
		AudioManager.play_variant("hit_heavy", 2, 0.42, 0.08, global_position)
	elif not silent_hit_sfx and info.has("knockback"):
		AudioManager.play_variant("hit", 3, 0.34, 0.09, global_position)
	hp -= dmg
	_knock += kb * (knockback_resist * (0.35 if blocked else 1.0))
	var crit: bool = bool(info.get("crit", false)) and not blocked
	var from_dir: Vector2 = kb.normalized() if kb.length() > 1.0 else Vector2.RIGHT
	if _rig != null:
		_rig.trigger_white_flash(0.09)
		_rig.impulse_squash(Vector2(1.24, 0.78))
		if info.has("knockback"):
			_rig.trigger_shudder(3.2, 0.12, from_dir)
			_rig.impulse_recoil(from_dir * (4.5 * knockback_resist))
	if info.has("knockback"):
		var spark_pos: Vector2 = global_position + Vector2(0, -_height * 0.5) - (from_dir if kb.length() > 1.0 else Vector2.ZERO) * radius * 0.6
		var scol: Color = Color(0.65, 0.88, 1.0) if blocked else (Color(1.0, 0.82, 0.35) if crit else Color(1.0, 0.95, 0.85))
		BurstFX.spawn(get_parent(), spark_pos, scol, 30.0 if crit else 20.0, 7 if crit else 4, false, 0.16)
		if crit:
			PixelFX.spawn(get_parent(), "crit-hit", spark_pos, {
				"scale": Vector2(0.85, 0.85),
				"modulate": Color(1.4, 1.2, 0.75, 1.0),
				"speed_scale": 1.65,
				"z_index": 7,
			})
		else:
			PixelFX.spawn(get_parent(), "hit-spark", spark_pos, {
				"rotation": from_dir.angle(),
				"scale": Vector2(0.75, 0.75),
				"modulate": Color(0.75, 1.0, 1.35, 1.0) if blocked else Color(1.3, 1.25, 1.15, 1.0),
				"speed_scale": 1.75,
				"z_index": 7,
			})
	var col: Color = Color(0.68, 0.88, 1.0) if blocked else (Color(1.0, 0.85, 0.3) if crit else Color(1, 1, 1))
	if info.has("color") and not blocked:
		col = info["color"]
	var txt: String = ("BLOQUEADO %d" % int(round(dmg))) if blocked else (("%d!" if crit else "%d") % int(round(dmg)))
	FloatText.spawn(get_parent(), global_position + Vector2(0, -_height * 0.8), txt, col, 14 if blocked else (22 if crit else 16))
	EventBus.emit_signal("enemy_damaged", self, int(dmg))
	if hp <= 0.0:
		die()
	return dmg


func apply_burn(damage_per_tick: float, duration: float) -> void:
	_burn_damage = maxf(_burn_damage, damage_per_tick)
	_burn_time = maxf(_burn_time, duration)
	if _embers == null:
		_embers = EnvUtil.make_embers(Color(1.0, 0.72, 0.3, 0.95), Color(1.0, 0.25, 0.08, 0.7), 10, Vector2(radius * 0.7, 6.0), 52.0, 0.6)
		_embers.preprocess = 0.0
		_embers.position = Vector2(0, -_height * 0.35)
		add_child(_embers)
	_embers.emitting = true


func apply_vulnerable(duration: float) -> void:
	_vuln_time = maxf(_vuln_time, duration)


func mark_plasma(duration: float = 6.0) -> void:
	_plasma_time = duration


func is_plasma_marked() -> bool:
	return _plasma_time > 0.0


func clear_plasma() -> void:
	_plasma_time = 0.0


func apply_chill(slow_frac: float, duration: float) -> void:
	_chill_mult = minf(_chill_mult, 1.0 - clampf(slow_frac, 0.05, 0.65))
	_chill_time = maxf(_chill_time, duration)


func apply_poison(damage_per_tick: float, amp_frac: float, duration: float) -> void:
	_poison_dmg = maxf(_poison_dmg, damage_per_tick)
	_poison_amp = maxf(_poison_amp, amp_frac)
	_poison_time = maxf(_poison_time, duration)


func apply_stun(duration: float) -> void:
	_stun_time = maxf(_stun_time, duration)


func is_stunned() -> bool:
	return _stun_time > 0.0


func mark_frost(duration: float = 6.0) -> void:
	_frost_mark_time = duration


func is_frost_marked() -> bool:
	return _frost_mark_time > 0.0


func clear_frost() -> void:
	_frost_mark_time = 0.0


func mark_acid(duration: float = 6.0) -> void:
	_acid_mark_time = duration


func is_acid_marked() -> bool:
	return _acid_mark_time > 0.0


func clear_acid() -> void:
	_acid_mark_time = 0.0


func _update_status(delta: float) -> void:
	if _vuln_time > 0.0:
		_vuln_time -= delta
	if _plasma_time > 0.0:
		_plasma_time -= delta
	if _frost_mark_time > 0.0:
		_frost_mark_time -= delta
	if _acid_mark_time > 0.0:
		_acid_mark_time -= delta
	if _stun_time > 0.0:
		_stun_time -= delta
	if _chill_time > 0.0:
		_chill_time -= delta
		if _chill_time <= 0.0:
			_chill_mult = 1.0
	if _poison_time > 0.0:
		_poison_time -= delta
		_poison_tick -= delta
		if _poison_tick <= 0.0:
			_poison_tick = 0.5
			take_hit(_poison_dmg, {"color": Color(0.5, 0.95, 0.35)})
		if _poison_time <= 0.0:
			_poison_dmg = 0.0
			_poison_amp = 0.0
	if _burn_time > 0.0:
		_burn_time -= delta
		_burn_tick -= delta
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			take_hit(_burn_damage, {"color": Color(1.0, 0.55, 0.2)})
		if _burn_time <= 0.0:
			_burn_damage = 0.0
			if _embers != null:
				_embers.emitting = false


func die() -> void:
	if dead:
		return
	dead = true
	if _burn_time > 0.0:
		RunData.fire_kills += 1
	if _embers != null:
		_embers.emitting = false
	remove_from_group("enemy")
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	EventBus.emit_signal("enemy_killed", self)
	AudioManager.play_at("enemy_die", global_position, 0.55)
	BurstFX.spawn(get_parent(), global_position + Vector2(0, -radius * 1.5), Color(0.55, 0.9, 0.85), radius * 2.2, 10, false, 0.45)
	if not (self is BossZombieElite):
		PixelFX.spawn(get_parent(), "soul-rise", global_position, {
			"scale": Vector2(0.85, 0.85),
			"modulate": Color(0.7, 1.15, 1.1, 0.85),
			"speed_scale": 1.6,
			"z_index": 5,
		})
	_on_death()
	if is_elite and not (self is BossZombieElite):
		GameManager.hitstop(0.05)
		EventBus.emit_signal("screen_shake_requested", 6.0)
		BurstFX.spawn(get_parent(), global_position + Vector2(0, -_height * 0.5), Color(1.0, 0.72, 0.3), radius * 3.2, 16, true, 0.4)
	var edge_col := Color(0.75, 0.3, 1.0, 1.0) if (self is BossZombieElite) else Color(1.0, 0.45, 0.15, 1.0)
	if _rig != null:
		_rig.play_death_dissolve(edge_col, 0.35, queue_free)
	else:
		queue_free()


func _on_death() -> void:
	if is_bomber:
		_detonate_bomber()


# ─── Desenho: marcas e barra de vida (sombra usa Sprite2D dedicado) ──────────
func _draw() -> void:
	if _front_shield_mult() < 1.0:
		var f_ang: float = _facing_vec.angle()
		var span: float = deg_to_rad(58.0)
		var sh_center := Vector2(0, -_height * 0.22)
		var sh_r: float = radius + 9.0
		draw_arc(sh_center, sh_r, f_ang - span, f_ang + span, 16, Color(0.48, 0.88, 1.0, 0.88), 4.0)
		draw_circle(sh_center + Vector2.from_angle(f_ang - span) * sh_r, 3.0, Color(0.85, 0.96, 1.0, 0.95))
		draw_circle(sh_center + Vector2.from_angle(f_ang + span) * sh_r, 3.0, Color(0.85, 0.96, 1.0, 0.95))
	if _plasma_time > 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_bob_t * 5.0)
		var spin: float = _bob_t * 1.6
		var pc := Color(0.85, 0.35, 1.0, 0.9)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.38))
		for i in range(6):
			var a0: float = spin + i * TAU / 6.0
			draw_arc(Vector2.ZERO, radius * 1.6, a0, a0 + TAU / 6.0 * 0.62, 8, pc, 4.0)
		draw_arc(Vector2.ZERO, radius * (1.05 + 0.15 * pulse), 0.0, TAU, 24, Color(1.0, 0.6, 1.0, 0.25 + 0.35 * pulse), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var top_p: float = -_height - 10.0 - 3.0 * pulse
		draw_colored_polygon(PackedVector2Array([Vector2(0, top_p - 7), Vector2(5, top_p), Vector2(0, top_p + 7), Vector2(-5, top_p)]), Color(0.95, 0.55, 1.0, 0.75 + 0.25 * pulse))
	if _frost_mark_time > 0.0:
		var pulse_f: float = 0.5 + 0.5 * sin(_bob_t * 4.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, radius * 1.45, 0.0, TAU, 18, Color(0.42, 0.95, 1.0, 0.55 + 0.3 * pulse_f), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tf: float = -_height - 12.0 - 2.0 * pulse_f
		draw_colored_polygon(PackedVector2Array([Vector2(0, tf - 6), Vector2(5, tf), Vector2(0, tf + 6), Vector2(-5, tf)]), Color(0.48, 0.96, 1.0, 0.9))
	if _acid_mark_time > 0.0:
		var pulse_a: float = 0.5 + 0.5 * sin(_bob_t * 4.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
		draw_arc(Vector2.ZERO, radius * 1.45, 0.0, TAU, 18, Color(0.55, 0.96, 0.24, 0.55 + 0.3 * pulse_a), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var ta: float = -_height - 12.0 - 2.0 * pulse_a
		draw_circle(Vector2(0, ta), 4.5, Color(0.65, 0.98, 0.28, 0.92))
	if _stun_time > 0.0:
		var st_spin: float = _bob_t * 2.4
		draw_set_transform(Vector2(0, -_height - 18.0), 0.0, Vector2(1.0, 0.38))
		draw_arc(Vector2.ZERO, radius * 0.95, st_spin, st_spin + PI * 1.4, 14, Color(0.55, 0.96, 1.0, 0.95), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _vuln_time > 0.0:
		var top: float = -_height - 14.0
		draw_colored_polygon(PackedVector2Array([Vector2(-6, top), Vector2(6, top), Vector2(0, top + 9)]), Color(1.0, 0.3, 0.3, 0.9))
	if not (self is BossZombieElite) and hp < max_hp:
		var w: float = radius * (2.4 if is_elite else 2.0)
		var bh: float = 5.0 if is_elite else 3.5
		var y: float = -_height - 8.0
		draw_rect(Rect2(-w * 0.5, y, w, bh), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-w * 0.5, y, w * clampf(hp / max_hp, 0.0, 1.0), bh), Color(0.95, 0.62, 0.22) if is_elite else Color(0.9, 0.25, 0.25))
