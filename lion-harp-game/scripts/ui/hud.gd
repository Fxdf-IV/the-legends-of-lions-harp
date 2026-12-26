# scripts/ui/hud.gd
# HUD da dungeon: busto dinâmico, HP com trailing bar, relógio em medalhão,
# arsenal com infusões em ícones, slots quadrados de habilidades, minimapa e avisos.
class_name GameHUD
extends CanvasLayer

var hero: HeroBase = null
var dungeon: Node = null

var _portrait: TextureRect
var _portrait_frame: PanelContainer
var _tex_portrait_normal: Texture2D
var _tex_portrait_raged: Texture2D
var _hp_bar: ProgressBar
var _stamina_bar: ProgressBar
var _hp_trail_bar: ProgressBar
var _shield_bar: ProgressBar
var _hp_trail_val: float = 1.0
var _hp_label: Label
var _stats_label: Label
var _xp_bar: ProgressBar
var _level_label: Label
var _milestone_label: Label
var _milestone_badge: PanelContainer
var _last_milestone_lv: int = -1
var _timer_label: Label
var _timer_sub: Label
var _gold_label: Label
var _kills_label: Label
var _slots: Array = []
var _dash_slot: Dictionary = {}
var _active_slot: Dictionary = {}
var _ult_slot: Dictionary = {}
var _crit_pill: PanelContainer
var _back_pill: PanelContainer
var _curse_pill: PanelContainer
var _curse_label: Label
var _crystal_pill: PanelContainer
var _bounty_pill: PanelContainer
var _bounty_label: Label
var _flow_pill: PanelContainer
var _flow_label: Label
var _stealth_pill: PanelContainer
var _challenge_pill: PanelContainer
var _challenge_label: Label
var _glyph_pill: PanelContainer
var _glyph_label: Label
var _conduit_pill: PanelContainer
var _streak_pill: PanelContainer
var _streak_label: Label
var _shrine_pill: PanelContainer
var _shrine_label: Label
var _radar_title: Label
var _last_biome_diff_key: String = ""
var _plasma_label: Label
var _beast_label: Label
var _boss_panel: PanelContainer
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_trail_bar: ProgressBar
var _boss_trail_val: float = 1.0
var _boss_name: Label
var _hint_panel: PanelContainer
var _hint_label: Label
var _hint_time: float = 0.0
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _boss: Node = null
var _radar: MiniRadar = null
var _offscreen: OffscreenIndicators = null
var _reticle: AimReticle = null
var _pulse_t: float = 0.0
var _last_ult_on: int = -1
var _hp_bar_mode: int = -1
var _boss_bar_mode: String = ""
var _radar_accum: float = 0.0
var _radar_frame: int = 0
var _frame_style_normal: StyleBox
var _frame_style_raged: StyleBox
var _slot_style_normal: StyleBox
var _slot_style_ready: StyleBox
var _hotbar_style_idle: StyleBox
var _hotbar_style_active: StyleBox


class MiniRadar extends Control:
	var dungeon_ref: Node = null
	var hero_ref: HeroBase = null
	const ARENA_SIZE_FALLBACK: Vector2 = Vector2(2560.0, 1664.0)

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x <= 4.0 or sz.y <= 4.0:
			return
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.055, 0.042, 0.032, 0.88))
		var arena_size: Vector2 = ARENA_SIZE_FALLBACK
		if dungeon_ref != null and is_instance_valid(dungeon_ref):
			var arena_rect: Variant = dungeon_ref.get("ARENA")
			if arena_rect is Rect2:
				arena_size = (arena_rect as Rect2).size
		var sc: Vector2 = Vector2(sz.x / arena_size.x, sz.y / arena_size.y)

		if dungeon_ref != null and is_instance_valid(dungeon_ref):
			var walk_rects: Variant = dungeon_ref.get("_walkable_rects")
			if typeof(walk_rects) == TYPE_ARRAY and not (walk_rects as Array).is_empty():
				for wr in walk_rects:
					var w_r: Rect2 = Rect2((wr as Rect2).position * sc, (wr as Rect2).size * sc)
					draw_rect(w_r, Color(0.18, 0.15, 0.13, 0.94))
			else:
				draw_rect(Rect2(Vector2.ZERO, sz), Color(0.14, 0.11, 0.09, 0.88))
			var blocks: Variant = dungeon_ref.get("_block_rects")
			if typeof(blocks) == TYPE_ARRAY:
				for r in blocks:
					var br: Rect2 = Rect2(r.position * sc, r.size * sc)
					draw_rect(br, Color(0.42, 0.35, 0.27, 0.95))

			var res_v: Variant = dungeon_ref.get("_resonance_pillars")
			if typeof(res_v) == TYPE_ARRAY:
				for rp in res_v:
					if is_instance_valid(rp) and rp is Node2D:
						var rstate: String = String(rp.get("state"))
						var rpos: Vector2 = (rp as Node2D).position * sc
						if rstate == "done":
							draw_circle(rpos, 2.8, Color(1.0, 0.84, 0.35, 0.7))
						elif rstate == "active":
							var rr: float = 3.8 + 0.8 * sin(Time.get_ticks_msec() * 0.01)
							draw_arc(rpos, rr, 0.0, TAU, 14, Color(0.45, 0.95, 1.0, 1.0), 1.5)
						else:
							draw_arc(rpos, 3.0, 0.0, TAU, 12, Color(0.68, 0.88, 1.0, 0.88), 1.2)

			var fnt_v: Variant = dungeon_ref.get("_fountain")
			if is_instance_valid(fnt_v) and fnt_v is Node2D:
				var fnt: Node2D = fnt_v
				var fcol := Color(0.35, 0.9, 1.0, 0.95) if bool(fnt.get("enabled")) else Color(0.28, 0.45, 0.55, 0.55)
				draw_circle(fnt.position * sc, 3.2, fcol)

			var ch_v: Variant = dungeon_ref.get("_chest")
			if is_instance_valid(ch_v) and ch_v is Node2D:
				var ch: Node2D = ch_v
				if bool(ch.get("enabled")):
					draw_circle(ch.position * sc, 3.3, Color(1.0, 0.85, 0.35, 0.95))

			var bs_v: Variant = dungeon_ref.get("_boss")
			if is_instance_valid(bs_v) and bs_v is Node2D:
				var bs: Node2D = bs_v
				if not bool(bs.get("dead")):
					draw_circle(bs.position * sc, 4.4, Color(0.88, 0.35, 1.0, 1.0))

			var mr_v: Variant = dungeon_ref.get("_merchant")
			if is_instance_valid(mr_v) and mr_v is Node2D and bool(mr_v.get("enabled")):
				draw_circle((mr_v as Node2D).position * sc, 3.6, Color(0.4, 1.0, 0.55, 0.98))

			var lr_v: Variant = dungeon_ref.get("_lore_stone")
			if is_instance_valid(lr_v) and lr_v is Node2D and bool(lr_v.get("enabled")):
				draw_circle((lr_v as Node2D).position * sc, 3.0, Color(0.62, 0.92, 1.0, 0.92))

			var sh_v: Variant = dungeon_ref.get("_biome_shrine")
			if is_instance_valid(sh_v) and sh_v is Node2D and bool(sh_v.get("enabled")):
				draw_circle((sh_v as Node2D).position * sc, 3.4, Color(0.55, 1.0, 0.85, 0.98))

			var pt_v: Variant = dungeon_ref.get("_extraction_portal")
			if is_instance_valid(pt_v) and pt_v is Node2D and bool(pt_v.get("enabled")):
				var pp: Vector2 = (pt_v as Node2D).position * sc
				var pulse_r: float = 4.2 + 0.8 * sin(Time.get_ticks_msec() * 0.008)
				var dpts := PackedVector2Array([pp + Vector2(0, -pulse_r), pp + Vector2(pulse_r, 0), pp + Vector2(0, pulse_r), pp + Vector2(-pulse_r, 0)])
				draw_colored_polygon(dpts, Color(0.35, 0.95, 1.0, 1.0))

			var ca_v: Variant = dungeon_ref.get("_cursed_altar")
			if is_instance_valid(ca_v) and ca_v is Node2D and bool(ca_v.get("enabled")):
				draw_circle((ca_v as Node2D).position * sc, 3.0, Color(0.98, 0.28, 0.45, 0.95))

			var cp_v: Variant = dungeon_ref.get("_challenge_portal")
			if is_instance_valid(cp_v) and cp_v is Node2D and bool(cp_v.get("enabled")):
				var cpp: Vector2 = (cp_v as Node2D).position * sc
				var cdpts := PackedVector2Array([cpp + Vector2(0, -3.6), cpp + Vector2(3.6, 0), cpp + Vector2(0, 3.6), cpp + Vector2(-3.6, 0)])
				draw_colored_polygon(cdpts, Color(0.86, 0.54, 1.0))

		if is_inside_tree():
			for e in get_tree().get_nodes_in_group("enemy"):
				if is_instance_valid(e) and e is Node2D and not bool(e.get("dead")):
					var ep: Vector2 = e.global_position * sc
					if ep.x >= 0.0 and ep.x <= sz.x and ep.y >= 0.0 and ep.y <= sz.y:
						draw_circle(ep, 1.8, Color(0.95, 0.28, 0.25, 0.85))

		if hero_ref != null and is_instance_valid(hero_ref):
			var hp: Vector2 = (hero_ref.global_position * sc).clamp(Vector2(3, 3), sz - Vector2(3, 3))
			var dir: Vector2 = Vector2.from_angle(hero_ref.facing_angle)
			var side: Vector2 = dir.orthogonal()
			var hcol := Color(1.0, 0.45, 0.22) if hero_ref.is_ultimate_active() else Color(1.0, 0.88, 0.45)
			var pts := PackedVector2Array([hp + dir * 4.8, hp - dir * 3.0 + side * 3.0, hp - dir * 3.0 - side * 3.0])
			draw_colored_polygon(pts, hcol)

		draw_rect(Rect2(Vector2(1, 1), sz - Vector2(2, 2)), Color(0.62, 0.46, 0.25, 0.72), false, 1.0)


# Setas limpas e contidas na margem apontando apenas para objetivos prioritários fora de tela.
class OffscreenIndicators extends Control:
	const MARGIN: float = 28.0
	var dungeon_ref: Node = null

	func _draw() -> void:
		if not is_inside_tree():
			return
		var vp: Viewport = get_viewport()
		if vp == null:
			return
		var rect: Rect2 = Rect2(Vector2.ZERO, size)
		if rect.size.x <= 4.0 or rect.size.y <= 4.0:
			return
		if dungeon_ref == null or not is_instance_valid(dungeon_ref):
			return
		var xform: Transform2D = vp.get_canvas_transform()
		var center: Vector2 = rect.size * 0.5

		var bs_v: Variant = dungeon_ref.get("_boss")
		if is_instance_valid(bs_v) and bs_v is Node2D and not bool(bs_v.get("dead")):
			_draw_arrow_to(xform, rect, center, (bs_v as Node2D).global_position, Color(0.88, 0.35, 1.0))

		var ch_v: Variant = dungeon_ref.get("_chest")
		if is_instance_valid(ch_v) and ch_v is Node2D and bool(ch_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (ch_v as Node2D).global_position, UIKit.C_GOLD)

		var fnt_v: Variant = dungeon_ref.get("_fountain")
		if is_instance_valid(fnt_v) and fnt_v is Node2D and bool(fnt_v.get("enabled")) and RunData.hp < RunData.max_hp * 0.55:
			_draw_arrow_to(xform, rect, center, (fnt_v as Node2D).global_position, Color(0.35, 0.9, 1.0))

		var mr_v: Variant = dungeon_ref.get("_merchant")
		if is_instance_valid(mr_v) and mr_v is Node2D and bool(mr_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (mr_v as Node2D).global_position, Color(0.4, 1.0, 0.55))

		var pt_v: Variant = dungeon_ref.get("_extraction_portal")
		if is_instance_valid(pt_v) and pt_v is Node2D and bool(pt_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (pt_v as Node2D).global_position, Color(0.35, 0.95, 1.0))

		var cp_v: Variant = dungeon_ref.get("_challenge_portal")
		if is_instance_valid(cp_v) and cp_v is Node2D and bool(cp_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (cp_v as Node2D).global_position, Color(0.86, 0.54, 1.0))

		var res_v: Variant = dungeon_ref.get("_resonance_pillars")
		if typeof(res_v) == TYPE_ARRAY:
			for rp in res_v:
				if is_instance_valid(rp) and rp is Node2D and String(rp.get("state")) == "active":
					_draw_arrow_to(xform, rect, center, (rp as Node2D).global_position, Color(0.45, 0.95, 1.0))

	func _draw_arrow_to(xform: Transform2D, rect: Rect2, center: Vector2, world_pos: Vector2, color: Color) -> void:
		var screen_pos: Vector2 = xform * world_pos
		if rect.has_point(screen_pos):
			return
		var dir: Vector2 = (screen_pos - center).normalized()
		if dir == Vector2.ZERO:
			return
		var half: Vector2 = (rect.size * 0.5 - Vector2(MARGIN, MARGIN)).max(Vector2(4.0, 4.0))
		var tx: float = half.x / maxf(0.0001, absf(dir.x))
		var ty: float = half.y / maxf(0.0001, absf(dir.y))
		var pos: Vector2 = center + dir * minf(tx, ty)
		var side: Vector2 = dir.orthogonal()
		var outer_pts := PackedVector2Array([pos + dir * 11.0, pos - dir * 7.5 + side * 7.5, pos - dir * 7.5 - side * 7.5])
		var inner_pts := PackedVector2Array([pos + dir * 8.5, pos - dir * 5.5 + side * 5.5, pos - dir * 5.5 - side * 5.5])
		draw_colored_polygon(outer_pts, Color(0.04, 0.05, 0.07, 0.9))
		draw_colored_polygon(inner_pts, color)


# Mira customizada de alto contraste que reage ao Crítico Garantido e ao recuo -35%.
class AimReticle extends Control:
	var hero_ref: HeroBase = null

	func _draw() -> void:
		if not is_inside_tree() or DisplayServer.get_name() == "headless":
			return
		if get_tree().paused or hero_ref == null or not is_instance_valid(hero_ref):
			return
		if not hero_ref.combat_enabled or hero_ref.input_locked:
			return
		var vp: Viewport = get_viewport()
		if vp == null:
			return
		var mp: Vector2 = vp.get_mouse_position()
		var crit_on: bool = bool(RunData.peek_attack_flag("guaranteed_crit", false)) and not hero_ref.is_ultimate_active()
		var back_on: bool = hero_ref.is_backpedaling
		var ring_col: Color = UIKit.C_GOLD if crit_on else (Color(1.0, 0.58, 0.28) if back_on else Color(0.95, 0.92, 0.82, 0.92))
		var r: float = 11.0 if crit_on else 8.5
		draw_arc(mp, r, 0.0, TAU, 24, Color(0.05, 0.06, 0.08, 0.85), 4.0)
		draw_arc(mp, r, 0.0, TAU, 24, ring_col, 2.0)
		draw_circle(mp, 2.2, ring_col)
		var gap: float = r + 3.0
		var tick: float = 6.0 if crit_on else 4.5
		for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(mp + dir * gap, mp + dir * (gap + tick), Color(0.05, 0.06, 0.08, 0.85), 3.5)
			draw_line(mp + dir * gap, mp + dir * (gap + tick), ring_col, 1.8)
		if back_on:
			var aim_ang: float = hero_ref.facing_angle
			draw_arc(mp, r + 6.0, aim_ang + PI - 0.75, aim_ang + PI + 0.75, 12, Color(1.0, 0.62, 0.28, 0.9), 2.2)


func _ready() -> void:
	layer = 10
	if RunData.hero_type == "azlan":
		_tex_portrait_normal = UIKit.ui_tex("azlan_portrait.png")
		_tex_portrait_raged = UIKit.ui_tex("azlan_portrait_raged.png")
		if _tex_portrait_normal == null:
			_tex_portrait_normal = load(HeroAzlan.SPRITE_DIR + "azlan.png")
		if _tex_portrait_raged == null:
			_tex_portrait_raged = load(HeroAzlan.SPRITE_DIR + "azlan_raged.png")
	else:
		var portrait_file: String = "mage.png" if RunData.hero_type == "mage" else ("konan.png" if RunData.hero_type == "rogue" else ("paladin.png" if RunData.hero_type == "paladin" else "cleric.png"))
		if RunData.hero_type == "rogue" and UIKit.ui_tex("konan_portrait.png") != null:
			_tex_portrait_normal = UIKit.ui_tex("konan_portrait.png")
			_tex_portrait_raged = _tex_portrait_normal
		elif RunData.hero_type == "mage" and UIKit.ui_tex("edwin_portrait.png") != null:
			_tex_portrait_normal = UIKit.ui_tex("edwin_portrait.png")
			_tex_portrait_raged = UIKit.ui_tex("edwin_portrait_dwarf.png") if UIKit.ui_tex("edwin_portrait_dwarf.png") != null else _tex_portrait_normal
		else:
			_tex_portrait_normal = load(HeroAzlan.SPRITE_DIR + portrait_file)
			_tex_portrait_raged = _tex_portrait_normal
	_build()
	EventBus.hint_requested.connect(show_hint)
	EventBus.hero_damaged.connect(_on_hero_damaged)
	EventBus.boss_spawned.connect(_on_boss_spawned)


func _build() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Vinheta de dano
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = load("res://assets/shaders/damage_vignette.gdshader")
	if shader != null:
		_vignette_mat = ShaderMaterial.new()
		_vignette_mat.shader = shader
		_vignette_mat.set_shader_parameter("intensity", 0.0)
		_vignette.material = _vignette_mat
	else:
		_vignette.color = Color(0, 0, 0, 0)
	root.add_child(_vignette)

	# Painel do Herói (topo-esquerdo): retrato 68x68 em latão, HP rubi com brilho, XP âmbar e badge de marco
	var hp_panel := PanelContainer.new()
	hp_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_frame", 14, 12, 10))
	hp_panel.position = Vector2(16, 16)
	root.add_child(hp_panel)
	var hp_outer := HBoxContainer.new()
	hp_outer.add_theme_constant_override("separation", 11)
	hp_panel.add_child(hp_outer)

	_frame_style_normal = UIKit.tex_box("panel_gold", 10, 4, 4)
	_frame_style_raged = UIKit.tex_box("panel_raged", 10, 4, 4)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(68, 68)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_portrait_frame.add_theme_stylebox_override("panel", _frame_style_normal)
	hp_outer.add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.texture = _tex_portrait_normal
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_frame.add_child(_portrait)

	var hp_vb := VBoxContainer.new()
	hp_vb.add_theme_constant_override("separation", 4)
	hp_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_outer.add_child(hp_vb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	hp_vb.add_child(row)
	_level_label = UIKit.label("Nv 1", 18, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 4)
	_level_label.add_theme_font_override("font", UIKit.title_font())
	row.add_child(_level_label)
	_milestone_badge = PanelContainer.new()
	_milestone_badge.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.22, 0.14, 0.05, 0.94), Color(UIKit.C_GOLD.r, UIKit.C_GOLD.g, UIKit.C_GOLD.b, 0.68), 6, 1))
	_milestone_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_milestone_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_milestone_badge.visible = false
	_milestone_label = UIKit.label("", 11, UIKit.C_WARM, HORIZONTAL_ALIGNMENT_LEFT, 2)
	_milestone_badge.add_child(_milestone_label)
	row.add_child(_milestone_badge)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_hp_label = UIKit.label("100 / 100", 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, 3)
	row.add_child(_hp_label)

	# Trailing damage bar + barra de vida rubi com reflexo especular superior + sobrecarga de escudo
	var hp_stack := Control.new()
	hp_stack.custom_minimum_size = Vector2(248, 17)
	hp_vb.add_child(hp_stack)
	_hp_trail_bar = UIKit.bar(Color(0.96, 0.78, 0.42, 0.88), Vector2(248, 17))
	_hp_trail_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_trail_bar.value = 1.0
	hp_stack.add_child(_hp_trail_bar)
	_hp_bar = UIKit.bar(Color(0.79, 0.16, 0.18), Vector2(248, 17), Color(0, 0, 0, 0))
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bar.value = 1.0
	hp_stack.add_child(_hp_bar)
	var hp_gloss := ColorRect.new()
	hp_gloss.color = Color(1.0, 0.90, 0.84, 0.22)
	hp_gloss.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hp_gloss.offset_left = 2
	hp_gloss.offset_right = -2
	hp_gloss.offset_top = 2
	hp_gloss.offset_bottom = 5
	hp_gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_stack.add_child(hp_gloss)
	_shield_bar = UIKit.bar(Color(0.45, 0.88, 1.0, 0.78), Vector2(248, 5), Color(0, 0, 0, 0))
	_shield_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_shield_bar.offset_top = -5
	_shield_bar.value = 0.0
	_shield_bar.visible = false
	hp_stack.add_child(_shield_bar)

	_stamina_bar = UIKit.bar(StaminaBar.COL_READY, Vector2(248, 7))
	_stamina_bar.value = 1.0
	hp_vb.add_child(_stamina_bar)

	# Faixa âmbar de XP integrada ao cluster do herói (sem faixa fria cruzando o topo da tela)
	_xp_bar = UIKit.bar(Color(0.92, 0.66, 0.20), Vector2(248, 8))
	_xp_bar.value = 0.0
	hp_vb.add_child(_xp_bar)

	_stats_label = UIKit.label("FOR 0 · DEX 0 · CON 0", 11, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2)
	hp_vb.add_child(_stats_label)

	# Badges compactos com ícones reais em fluxo abaixo do painel de HP (sem poluir o centro)
	var pills_flow := HFlowContainer.new()
	pills_flow.position = Vector2(16, 128)
	pills_flow.custom_minimum_size = Vector2(360, 0)
	pills_flow.add_theme_constant_override("h_separation", 6)
	pills_flow.add_theme_constant_override("v_separation", 5)
	pills_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pills_flow)

	_crit_pill = _make_badge_pill(pills_flow, "crit", "CRÍTICO", Color(0.24, 0.16, 0.05, 0.92), UIKit.C_GOLD, UIKit.C_GOLD).pill
	_back_pill = _make_badge_pill(pills_flow, "backpedal", "-35%", Color(0.22, 0.11, 0.06, 0.92), Color(1.0, 0.56, 0.25), Color(1.0, 0.72, 0.4)).pill
	var curse_b := _make_badge_pill(pills_flow, "curse", "2×", Color(0.24, 0.06, 0.10, 0.92), Color(0.98, 0.28, 0.45), Color(1.0, 0.45, 0.58))
	_curse_pill = curse_b.pill
	_curse_label = curse_b.label
	_crystal_pill = _make_badge_pill(pills_flow, "crystal", "FUGA", Color(0.06, 0.18, 0.22, 0.92), Color(0.4, 0.95, 1.0), Color(0.45, 0.95, 1.0)).pill
	var bounty_b := _make_badge_pill(pills_flow, "trophy", "CAÇA 0/10", Color(0.24, 0.16, 0.04, 0.94), Color(1.0, 0.78, 0.25), Color(1.0, 0.85, 0.35))
	_bounty_pill = bounty_b.pill
	_bounty_label = bounty_b.label
	var flow_b := _make_badge_pill(pills_flow, "star", "MANA 0/5", Color(0.08, 0.16, 0.26, 0.94), Color(0.45, 0.92, 1.0), Color(0.55, 0.94, 1.0))
	_flow_pill = flow_b.pill
	_flow_label = flow_b.label
	_stealth_pill = _make_badge_pill(pills_flow, "dash", "FURTIVA", Color(0.09, 0.10, 0.13, 0.94), Color(0.61, 0.64, 0.69), Color(0.93, 0.95, 0.97)).pill
	var chal_b := _make_badge_pill(pills_flow, "star", "DESAFIO", Color(0.18, 0.08, 0.26, 0.94), Color(0.88, 0.56, 1.0), Color(0.92, 0.68, 1.0))
	_challenge_pill = chal_b.pill
	_challenge_label = chal_b.label
	var glyph_b := _make_badge_pill(pills_flow, "shield", "GLIFO", Color(0.14, 0.10, 0.22, 0.94), Color(0.72, 0.58, 1.0), Color(0.8, 0.68, 1.0))
	_glyph_pill = glyph_b.pill
	_glyph_label = glyph_b.label
	_conduit_pill = _make_badge_pill(pills_flow, "star", "CONDUÍTE", Color(0.22, 0.18, 0.05, 0.94), UIKit.C_GOLD, UIKit.C_GOLD).pill
	var streak_b := _make_badge_pill(pills_flow, "fire", "×0", Color(0.22, 0.17, 0.05, 0.94), UIKit.C_GOLD, UIKit.C_GOLD)
	_streak_pill = streak_b.pill
	_streak_label = streak_b.label
	var shrine_b := _make_badge_pill(pills_flow, "shrine", "30s", Color(0.05, 0.20, 0.17, 0.94), Color(0.55, 1.0, 0.85), Color(0.55, 1.0, 0.85))
	_shrine_pill = shrine_b.pill
	_shrine_label = shrine_b.label

	# Placa de Chefe (topo central — aparece somente enquanto um chefe estiver vivo)
	_boss_panel = PanelContainer.new()
	_boss_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_raged", 14, 16, 9))
	_place_center(_boss_panel, true, 16.0)
	_boss_panel.custom_minimum_size = Vector2(360, 0)
	_boss_panel.visible = false
	root.add_child(_boss_panel)
	_boss_box = VBoxContainer.new()
	_boss_box.add_theme_constant_override("separation", 4)
	_boss_box.visible = false
	_boss_panel.add_child(_boss_box)
	_boss_name = UIKit.label("ZUMBI ELITE", 15, Color(0.95, 0.72, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 3)
	_boss_name.add_theme_font_override("font", UIKit.title_font())
	_boss_box.add_child(_boss_name)
	var boss_stack := Control.new()
	boss_stack.custom_minimum_size = Vector2(328, 15)
	_boss_box.add_child(boss_stack)
	_boss_trail_bar = UIKit.bar(Color(0.98, 0.82, 0.46, 0.88), Vector2(328, 15))
	_boss_trail_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_trail_bar.value = 1.0
	boss_stack.add_child(_boss_trail_bar)
	_boss_bar = UIKit.bar(Color(0.65, 0.22, 0.8), Vector2(328, 15), Color(0, 0, 0, 0))
	_boss_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	boss_stack.add_child(_boss_bar)
	# Marcador de 50% (limiar de Fúria do Chefe)
	var fury_tick := ColorRect.new()
	fury_tick.color = Color(1.0, 0.94, 0.78, 0.78)
	fury_tick.set_anchors_preset(Control.PRESET_VCENTER_WIDE)
	fury_tick.anchor_left = 0.5
	fury_tick.anchor_right = 0.5
	fury_tick.offset_left = -1
	fury_tick.offset_right = 1
	fury_tick.offset_top = 1
	fury_tick.offset_bottom = -1
	fury_tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_stack.add_child(fury_tick)

	# Cluster Topo-Direito (inspirado na referência Stardew HD-2D): Tempo, Ouro e Abates unidos em nogueira/latão
	var res_panel := PanelContainer.new()
	res_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_frame", 14, 14, 10))
	_place_corner_right(res_panel, true, Vector2(-16, 16))
	res_panel.custom_minimum_size = Vector2(204, 0)
	root.add_child(res_panel)
	var res_vb := VBoxContainer.new()
	res_vb.add_theme_constant_override("separation", 5)
	res_panel.add_child(res_vb)
	var time_hb := HBoxContainer.new()
	time_hb.add_theme_constant_override("separation", 8)
	time_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	time_hb.add_child(UIKit.ui_icon("star", 20))
	var time_col := VBoxContainer.new()
	time_col.add_theme_constant_override("separation", 0)
	time_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_label = UIKit.label("00:00", 23, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	_timer_label.add_theme_font_override("font", UIKit.title_font())
	time_col.add_child(_timer_label)
	_timer_sub = UIKit.label("", 11, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, 2)
	time_col.add_child(_timer_sub)
	time_hb.add_child(time_col)
	res_vb.add_child(time_hb)
	res_vb.add_child(UIKit.divider(UIKit.C_BRASS, 0.55, 1))
	var gold_hb := HBoxContainer.new()
	gold_hb.add_theme_constant_override("separation", 8)
	gold_hb.add_child(UIKit.ui_icon("gold", 20))
	_gold_label = UIKit.label("Ouro 0", 16, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 3)
	_gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_hb.add_child(_gold_label)
	res_vb.add_child(gold_hb)
	var kills_hb := HBoxContainer.new()
	kills_hb.add_theme_constant_override("separation", 8)
	kills_hb.add_child(UIKit.ui_icon("skull", 20))
	_kills_label = UIKit.label("Abates 0", 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 3)
	_kills_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kills_hb.add_child(_kills_label)
	res_vb.add_child(kills_hb)

	# Dock Unificado Inferior Central: [1][2][3] armas/magias (38x38) | divisória latão | [ESP][Q/RMB][R] (56x56)
	_hotbar_style_idle = UIKit.tex_box("card_frame", 10, 8, 6)
	_hotbar_style_active = UIKit.tex_box("panel_gold", 10, 8, 6)

	var dock_panel := PanelContainer.new()
	dock_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_frame", 14, 12, 8))
	_place_center(dock_panel, false, -14.0)
	root.add_child(dock_panel)

	var dock_hb := HBoxContainer.new()
	dock_hb.add_theme_constant_override("separation", 10)
	dock_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_panel.add_child(dock_hb)

	var slots_box := HBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 8)
	slots_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock_hb.add_child(slots_box)
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(170, 68)
		p.add_theme_stylebox_override("panel", _hotbar_style_idle)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 7)
		p.add_child(hb)
		var ico_box := PanelContainer.new()
		ico_box.custom_minimum_size = Vector2(46, 46)
		ico_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ib_sb := StyleBoxFlat.new()
		ib_sb.bg_color = Color(0.082, 0.055, 0.039, 0.96)
		ib_sb.border_color = Color(UIKit.C_BRASS.r, UIKit.C_BRASS.g, UIKit.C_BRASS.b, 0.68)
		ib_sb.set_border_width_all(1)
		ib_sb.set_corner_radius_all(4)
		ib_sb.content_margin_left = 4
		ib_sb.content_margin_right = 4
		ib_sb.content_margin_top = 4
		ib_sb.content_margin_bottom = 4
		ico_box.add_theme_stylebox_override("panel", ib_sb)
		hb.add_child(ico_box)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(38, 38)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico_box.add_child(icon)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(vb)
		var key := UIKit.label("[%d]" % (i + 1), 11, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_LEFT, 2)
		var nm := UIKit.label("—", 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2)
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var inf_hb := HBoxContainer.new()
		inf_hb.add_theme_constant_override("separation", 3)
		var inf_ico := UIKit.ui_icon("fire", 14)
		inf_ico.visible = false
		var inf := UIKit.label("", 10, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_LEFT, 2)
		var pips: Array = []
		inf_hb.add_child(inf_ico)
		inf_hb.add_child(inf)
		for _pi in range(3):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(6, 6)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.visible = false
			inf_hb.add_child(pip)
			pips.append(pip)
		vb.add_child(key)
		vb.add_child(nm)
		vb.add_child(inf_hb)
		slots_box.add_child(p)
		_slots.append({"panel": p, "icon": icon, "ico_box": ico_box, "name": nm, "inf": inf, "inf_icon": inf_ico, "pips": pips})

	# Divisória vertical sutil de latão separando Arsenal e Habilidades
	var dock_sep_wrap := MarginContainer.new()
	dock_sep_wrap.add_theme_constant_override("margin_top", 4)
	dock_sep_wrap.add_theme_constant_override("margin_bottom", 4)
	dock_sep_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dock_sep := ColorRect.new()
	dock_sep.custom_minimum_size = Vector2(2, 58)
	dock_sep.color = Color(UIKit.C_BRASS.r, UIKit.C_BRASS.g, UIKit.C_BRASS.b, 0.58)
	dock_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_sep_wrap.add_child(dock_sep)
	dock_hb.add_child(dock_sep_wrap)

	# Habilidades integradas no dock ([ESP] [Q/RMB] [R] em molduras 56x56 skill_slot / skill_slot_ready)
	_slot_style_normal = UIKit.tex_box("skill_slot", 10, 4, 4)
	_slot_style_ready = UIKit.tex_box("skill_slot_ready", 10, 4, 4)
	var ab_row := HBoxContainer.new()
	ab_row.add_theme_constant_override("separation", 8)
	ab_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock_hb.add_child(ab_row)
	var is_edwin: bool = RunData.hero_type == "mage"
	_dash_slot = _make_skill_slot(ab_row, "blink" if is_edwin else "dash", GameManager.describe_action("dash"), Color(0.61, 0.43, 1.0) if is_edwin else Color(0.55, 0.88, 1.0))
	_active_slot = _make_skill_slot(ab_row, "shockwave" if is_edwin else "active", GameManager.describe_action("active_skill"), Color(0.52, 0.85, 1.0) if is_edwin else Color(1.0, 0.58, 0.35))
	_ult_slot = _make_skill_slot(ab_row, "wild_surge" if is_edwin else "ult", GameManager.describe_action("ultimate"), Color(0.75, 0.48, 1.0) if is_edwin else Color(1.0, 0.42, 0.25))

	_plasma_label = UIKit.label("FUSÃO ELITE: PLASMA", 13, RunData.ELEMENT_COLORS["plasma"], HORIZONTAL_ALIGNMENT_CENTER)
	_place_center(_plasma_label, false, -116.0)
	_plasma_label.custom_minimum_size = Vector2(520, 0)
	_plasma_label.visible = false
	root.add_child(_plasma_label)
	_beast_label = UIKit.label("FORMA BESTIAL ATIVA — IMORTAL · GOLPES CURAM", 13, Color(1.0, 0.45, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
	_place_center(_beast_label, false, -116.0)
	_beast_label.custom_minimum_size = Vector2(640, 0)
	_beast_label.visible = false
	root.add_child(_beast_label)

	# Minimapa Tático (canto inferior direito ancorado à direita)
	var radar_panel := PanelContainer.new()
	radar_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_frame", 14, 10, 8))
	_place_corner_right(radar_panel, false, Vector2(-16, -16))
	radar_panel.custom_minimum_size = Vector2(178, 132)
	root.add_child(radar_panel)
	var r_vb := VBoxContainer.new()
	r_vb.add_theme_constant_override("separation", 4)
	radar_panel.add_child(r_vb)
	_radar_title = UIKit.label("ARENA TÁTICA", 11, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER, 2)
	r_vb.add_child(_radar_title)
	_radar = MiniRadar.new()
	_radar.dungeon_ref = dungeon
	_radar.hero_ref = hero
	_radar.custom_minimum_size = Vector2(154, 96)
	_radar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_vb.add_child(_radar)

	# Banner de dica e prompt de interação (hierarquia vertical limpa acima do dock unificado)
	_hint_panel = PanelContainer.new()
	_hint_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_frame", 14, 18, 8))
	_place_center(_hint_panel, false, -196.0)
	_hint_panel.custom_minimum_size = Vector2(720, 0)
	_hint_panel.visible = false
	root.add_child(_hint_panel)
	_hint_label = UIKit.label("", 15, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_panel.add_child(_hint_label)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", UIKit.tex_box("panel_gold", 14, 16, 6))
	_place_center(_prompt_panel, false, -144.0)
	_prompt_panel.custom_minimum_size = Vector2(360, 0)
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)
	_prompt_label = UIKit.label("", 16, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_prompt_panel.add_child(_prompt_label)

	_offscreen = OffscreenIndicators.new()
	_offscreen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offscreen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_offscreen.dungeon_ref = dungeon
	root.add_child(_offscreen)

	_reticle = AimReticle.new()
	_reticle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.hero_ref = hero
	root.add_child(_reticle)


func _make_badge_pill(parent: Control, icon_name: String, text: String, bg: Color, border: Color, text_col: Color) -> Dictionary:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIKit.pill_box(bg, border, 8, 3))
	pill.visible = false
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.add_child(UIKit.ui_icon(icon_name, 14))
	var lbl := UIKit.label(text, 11, text_col, HORIZONTAL_ALIGNMENT_LEFT, 2)
	hb.add_child(lbl)
	pill.add_child(hb)
	parent.add_child(pill)
	return {"pill": pill, "label": lbl}


func _make_skill_slot(parent: Control, icon_name: String, key_text: String, accent: Color) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(vb)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(56, 56)
	frame.add_theme_stylebox_override("panel", _slot_style_ready)
	vb.add_child(frame)

	var inner := Control.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(inner)

	var ico := UIKit.ui_icon(icon_name, 32)
	ico.set_anchors_preset(Control.PRESET_CENTER)
	ico.offset_left = -16
	ico.offset_top = -16
	ico.offset_right = 16
	ico.offset_bottom = 16
	inner.add_child(ico)

	var cd_shade := ColorRect.new()
	cd_shade.color = Color(0.055, 0.036, 0.025, 0.80)
	cd_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_shade.visible = false
	cd_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(cd_shade)

	var cd_lbl := UIKit.label("", 12, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 3)
	cd_lbl.set_anchors_preset(Control.PRESET_CENTER)
	cd_lbl.offset_left = -22
	cd_lbl.offset_right = 22
	cd_lbl.offset_top = -9
	cd_lbl.offset_bottom = 9
	inner.add_child(cd_lbl)

	var short_key: String = key_text.replace("Mouse Direito", "RMB").replace("Espaço", "ESP").to_upper()
	var key_lbl := UIKit.label(short_key, 10, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2)
	vb.add_child(key_lbl)

	return {"frame": frame, "icon": ico, "shade": cd_shade, "cd_label": cd_lbl, "accent": accent, "ready": -1}


func _update_skill_slot(slot: Dictionary, ready_frac: float, center_txt: String, is_ready: bool) -> void:
	var ready_i: int = 1 if is_ready else 0
	if int(slot["ready"]) != ready_i:
		slot["ready"] = ready_i
		(slot["frame"] as PanelContainer).add_theme_stylebox_override("panel", _slot_style_ready if is_ready else _slot_style_normal)
		(slot["icon"] as TextureRect).modulate = Color(1.06, 1.03, 0.96, 1.0) if is_ready else Color(0.62, 0.56, 0.50, 0.82)
	var shade: ColorRect = slot["shade"] as ColorRect
	var clamped: float = clampf(ready_frac, 0.0, 1.0)
	if clamped >= 0.999:
		shade.visible = false
	else:
		shade.visible = true
		shade.anchor_top = clamped
		shade.anchor_bottom = 1.0
	(slot["cd_label"] as Label).text = center_txt


func _place(c: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x
	c.offset_bottom = offset.y
	c.grow_horizontal = Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_END


func _place_center(c: Control, is_top: bool, y_offset: float) -> void:
	c.set_anchors_preset(Control.PRESET_CENTER_TOP if is_top else Control.PRESET_CENTER_BOTTOM)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_END if is_top else Control.GROW_DIRECTION_BEGIN
	c.offset_left = 0.0
	c.offset_right = 0.0
	if is_top:
		c.offset_top = y_offset
		c.offset_bottom = y_offset
	else:
		c.offset_top = y_offset
		c.offset_bottom = y_offset


func _place_corner_right(c: Control, is_top: bool, margin: Vector2) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_RIGHT if is_top else Control.PRESET_BOTTOM_RIGHT)
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.grow_vertical = Control.GROW_DIRECTION_END if is_top else Control.GROW_DIRECTION_BEGIN
	c.offset_left = margin.x
	c.offset_right = margin.x
	c.offset_top = margin.y
	c.offset_bottom = margin.y


func _process(delta: float) -> void:
	_pulse_t += delta
	var ult_on: bool = hero != null and is_instance_valid(hero) and hero.is_ultimate_active()

	# Retrato, HP + trailing bar, XP, nível e status
	var hp_frac: float = clampf(RunData.hp / maxf(1.0, RunData.max_hp), 0.0, 1.0)
	_hp_bar.value = hp_frac
	if hero != null and is_instance_valid(hero):
		_stamina_bar.value = hero.get_stamina_frac()
		_stamina_bar.modulate = Color(1.5, 0.55, 0.4) if hero.stamina_exhausted else Color.WHITE
	if _hp_trail_val < hp_frac:
		_hp_trail_val = hp_frac
	else:
		_hp_trail_val = lerpf(_hp_trail_val, hp_frac, minf(1.0, delta * 4.5))
	_hp_trail_bar.value = _hp_trail_val

	var edwin_dwarf: bool = RunData.hero_type == "mage" and hero != null and is_instance_valid(hero) and bool(hero.get("is_dwarf"))
	if RunData.hero_type == "mage":
		_portrait.texture = _tex_portrait_raged if edwin_dwarf else _tex_portrait_normal
	if int(ult_on) != _last_ult_on:
		_last_ult_on = int(ult_on)
		if RunData.hero_type == "azlan":
			_portrait.texture = _tex_portrait_raged if ult_on else _tex_portrait_normal
		_portrait_frame.add_theme_stylebox_override("panel", _frame_style_raged if ult_on else _frame_style_normal)
	if ult_on:
		if _hp_bar_mode != 0:
			_hp_bar_mode = 0
			UIKit.set_bar_color(_hp_bar, Color(1.0, 0.45, 0.2))
	else:
		var low_hp: bool = hp_frac < 0.32
		if low_hp:
			_hp_bar_mode = 1
			UIKit.set_bar_color(_hp_bar, Color(1.0, 0.25 + 0.2 * sin(_pulse_t * 8.0), 0.2))
		elif _hp_bar_mode != 2:
			_hp_bar_mode = 2
			UIKit.set_bar_color(_hp_bar, Color(0.79, 0.16, 0.18))

	var sh_val: int = int(ceil(float(hero.call("get_shield_hp")))) if (hero != null and is_instance_valid(hero) and hero.has_method("get_shield_hp")) else 0
	if _shield_bar != null:
		_shield_bar.visible = sh_val > 0
		if sh_val > 0:
			_shield_bar.value = clampf(float(sh_val) / maxf(1.0, float(RunData.max_hp)), 0.0, 1.0)
	_hp_label.text = ("%d / %d (+%d)" % [int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp, sh_val]) if sh_val > 0 else ("%d / %d" % [int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp])
	if RunData.hero_type == "mage":
		_stats_label.text = "INT %d  ·  WIS %d  ·  CHA %d" % [RunData.get_attribute("INT"), RunData.get_attribute("WIS"), RunData.get_attribute("CHA")]
	elif RunData.hero_type == "rogue":
		_stats_label.text = "DEX %d  ·  FOR %d  ·  WIS %d" % [RunData.get_attribute("DEX"), RunData.get_attribute("FOR"), RunData.get_attribute("WIS")]
	elif RunData.hero_type == "paladin":
		_stats_label.text = "FOR %d  ·  CON %d  ·  WIS %d" % [RunData.get_attribute("FOR"), RunData.get_attribute("CON"), RunData.get_attribute("WIS")]
	elif RunData.hero_type == "cleric":
		_stats_label.text = "WIS %d  ·  CHA %d  ·  CON %d" % [RunData.get_attribute("WIS"), RunData.get_attribute("CHA"), RunData.get_attribute("CON")]
	else:
		_stats_label.text = "FOR %d  ·  DEX %d  ·  CON %d" % [RunData.get_attribute("FOR"), RunData.get_attribute("DEX"), RunData.get_attribute("CON")]
	_xp_bar.value = float(RunData.current_xp) / maxf(1.0, RunData.xp_to_next_level)
	_level_label.text = "Nv %d" % RunData.current_level
	if _milestone_label != null and _last_milestone_lv != RunData.current_level:
		_last_milestone_lv = RunData.current_level
		if RunData.has_method("get_next_level_milestone"):
			var nxt_v: Variant = RunData.call("get_next_level_milestone", RunData.current_level)
			if typeof(nxt_v) == TYPE_DICTIONARY and not (nxt_v as Dictionary).is_empty():
				_milestone_label.text = "★ Marco Nv %d" % int((nxt_v as Dictionary).get("level", RunData.current_level))
			else:
				_milestone_label.text = ""
		else:
			_milestone_label.text = "★ Marco Nv 5" if RunData.current_level < 5 else ("★ Marco Nv 8" if RunData.current_level < 8 else "")
		if _milestone_badge != null:
			_milestone_badge.visible = _milestone_label.text != ""
	_gold_label.text = "Ouro %d" % RunData.gold
	_kills_label.text = "Abates %d" % RunData.kills

	_crit_pill.visible = bool(RunData.peek_attack_flag("guaranteed_crit", false)) and not ult_on
	_back_pill.visible = hero != null and is_instance_valid(hero) and hero.is_backpedaling
	if _curse_pill != null:
		var cursed: bool = RunData.is_cursed()
		_curse_pill.visible = cursed
		if cursed:
			_curse_label.text = "2× · %ds" % int(ceil(RunData.curse_time_left))
	if _crystal_pill != null:
		_crystal_pill.visible = RunData.has_escape_crystal
	if _bounty_pill != null:
		var b_on: bool = dungeon != null and bool(dungeon.get("bounty_active"))
		_bounty_pill.visible = b_on
		if b_on:
			_bounty_label.text = "CAÇA %d/%d · %ds" % [int(dungeon.get("bounty_kills")), int(dungeon.get("bounty_target")), int(ceil(float(dungeon.get("bounty_time_left"))))]
	if _flow_pill != null:
		if RunData.hero_type == "mage" and hero != null and is_instance_valid(hero) and hero.has_method("get_mana_stack_cap"):
			var stacks: int = int(hero.get("mana_stacks"))
			var cap: int = int(hero.call("get_mana_stack_cap"))
			_flow_pill.visible = stacks > 0
			_flow_label.text = "FLUXO %d/%d" % [stacks, cap]
		else:
			_flow_pill.visible = false
	if _stealth_pill != null:
		_stealth_pill.visible = hero != null and is_instance_valid(hero) and hero.has_method("is_stealthed") and bool(hero.call("is_stealthed"))
	if _challenge_pill != null:
		var ch_on: bool = dungeon != null and bool(dungeon.get("challenge_active"))
		_challenge_pill.visible = ch_on
		if ch_on:
			_challenge_label.text = "DESAFIO %d/%d · %ds" % [int(dungeon.get("challenge_kills")), int(dungeon.get("challenge_target")), int(ceil(float(dungeon.get("challenge_time_left"))))]
	if _glyph_pill != null:
		var glyph_id: String = String(RunData.get("active_glyph"))
		_glyph_pill.visible = glyph_id != ""
		if glyph_id != "":
			var glyph_names := {"vanguard": "Vanguarda", "alchemist": "Alquimista", "reaper": "Ceifador", "bastion": "Bastião"}
			_glyph_label.text = String(glyph_names.get(glyph_id, glyph_id.capitalize()))
	if _conduit_pill != null:
		_conduit_pill.visible = RunData.hero_type == "cleric" and hero != null and is_instance_valid(hero) and hero.has_method("is_conduit_charged") and bool(hero.call("is_conduit_charged"))
	if _streak_pill != null:
		var streak: int = int(RunData.get("killstreak"))
		_streak_pill.visible = streak >= 5
		if streak >= 5:
			var streak_col: Color = Color(0.85, 0.45, 1.0) if streak >= 50 else (Color(1.0, 0.48, 0.25) if streak >= 25 else UIKit.C_GOLD)
			_streak_label.text = "×%d" % streak
			_streak_label.add_theme_color_override("font_color", streak_col)
	if _shrine_pill != null:
		var shrine_t: float = float(RunData.get("shrine_buff_time"))
		_shrine_pill.visible = shrine_t > 0.0
		if shrine_t > 0.0:
			_shrine_label.text = "BÊNÇÃO %ds" % int(ceil(shrine_t))
	if _radar_title != null:
		var biome: String = String(dungeon.get("biome_name")) if dungeon != null else ""
		var diff: String = String(RunData.get("difficulty")) if RunData.get("difficulty") != null else "normal"
		var biome_diff_key: String = biome + "|" + diff
		if biome_diff_key != _last_biome_diff_key:
			_last_biome_diff_key = biome_diff_key
			var base_title: String = biome.to_upper() if biome != "" else "ARENA TÁTICA"
			if diff == "veteran":
				_radar_title.text = base_title + " · VETERANO"
				_radar_title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.2))
			elif diff == "nightmare":
				_radar_title.text = base_title + " · PESADELO"
				_radar_title.add_theme_color_override("font_color", Color(0.95, 0.25, 0.22))
			else:
				_radar_title.text = base_title
				_radar_title.add_theme_color_override("font_color", UIKit.C_MUTED)

	# Relógio
	_timer_label.text = UIKit.format_time(RunData.run_time)
	if dungeon != null:
		var boss_t: float = float(dungeon.get("boss_time"))
		if _boss != null and is_instance_valid(_boss) and not _boss.dead:
			var bname: String = String(_boss.display_name) if String(_boss.display_name) != "" else "Zumbi Elite"
			var bid: String = String(_boss.get("boss_id")) if _boss.get("boss_id") != null else "zombie_elite"
			if _boss_bar_mode != bid:
				_boss_bar_mode = bid
				var bcol := Color(0.65, 0.22, 0.8)
				var tcol := Color(0.92, 0.62, 1.0)
				if bid == "armored_knight":
					bcol = Color(0.28, 0.62, 0.92)
					tcol = Color(0.58, 0.88, 1.0)
				elif bid == "plague_lord":
					bcol = Color(0.32, 0.78, 0.26)
					tcol = Color(0.62, 0.96, 0.45)
				UIKit.set_bar_color(_boss_bar, bcol)
				_boss_name.add_theme_color_override("font_color", tcol)
			_timer_sub.text = "Derrote: %s" % bname
			_boss_box.visible = true
			if _boss_panel != null:
				_boss_panel.visible = true
			var bfrac: float = clampf(_boss.hp / maxf(1.0, _boss.max_hp), 0.0, 1.0)
			_boss_bar.value = bfrac
			if _boss_trail_val < bfrac:
				_boss_trail_val = bfrac
			else:
				_boss_trail_val = lerpf(_boss_trail_val, bfrac, minf(1.0, delta * 3.5))
			if _boss_trail_bar != null:
				_boss_trail_bar.value = _boss_trail_val
			_boss_name.text = bname.to_upper() + ("  · FÚRIA" if _boss.enraged else "")
		else:
			_boss_box.visible = false
			if _boss_panel != null:
				_boss_panel.visible = false
			_boss_trail_val = 1.0
			if RunData.boss_defeated:
				_timer_sub.text = "Chefe derrotado!"
			else:
				var sched_v: Variant = dungeon.get("boss_schedule")
				var bidx: int = int(dungeon.get("boss_index")) if dungeon.get("boss_index") != null else 0
				if typeof(sched_v) == TYPE_ARRAY and (sched_v as Array).size() > 1:
					_timer_sub.text = "Chefe %d/%d em %s" % [mini(bidx + 1, (sched_v as Array).size()), (sched_v as Array).size(), UIKit.format_time(maxf(0.0, boss_t - RunData.run_time))]
				else:
					_timer_sub.text = "Chefe em %s" % UIKit.format_time(maxf(0.0, boss_t - RunData.run_time))

	# Arsenal
	for i in range(_slots.size()):
		var s: Dictionary = _slots[i]
		var w: WeaponData = RunData.get_weapon(i)
		var beast_override: bool = ult_on and RunData.hero_type == "azlan"
		var active: bool = (i == RunData.active_slot and w != null) and not beast_override
		if s.get("active", -1) != int(active):
			s["active"] = int(active)
			s["panel"].add_theme_stylebox_override("panel", _hotbar_style_active if active else _hotbar_style_idle)
		s["panel"].modulate = Color(0.45, 0.35, 0.35, 0.75) if beast_override else (Color.WHITE if w != null else Color(0.76, 0.78, 0.8, 0.65))
		s["name"].text = w.weapon_name if w != null else "— vazio —"
		s["name"].add_theme_color_override("font_color", UIKit.C_TEXT if w != null else UIKit.C_MUTED)
		var icon: TextureRect = s["icon"]
		if w != null:
			var wtex: Texture2D = UIKit.weapon_icon_tex(w)
			icon.texture = wtex
			icon.visible = wtex != null
		else:
			icon.texture = null
			icon.visible = false
		var inf: Dictionary = RunData.get_infusion(i)
		var inf_icon: TextureRect = s["inf_icon"]
		var pips: Array = s.get("pips", [])
		if inf.is_empty():
			s["inf"].text = ""
			inf_icon.visible = false
			for pip in pips:
				(pip as ColorRect).visible = false
		else:
			var lv: int = int(inf["level"])
			var el: String = String(inf["element"])
			var rom: String = ["", "I", "II", "III"][clampi(lv, 0, 3)]
			var ecol: Color = RunData.ELEMENT_COLORS.get(el, UIKit.C_TEXT)
			s["inf"].text = rom
			s["inf"].add_theme_color_override("font_color", ecol)
			inf_icon.texture = UIKit.ui_tex("icons/icon_%s.png" % el)
			inf_icon.visible = inf_icon.texture != null
			for pi in range(pips.size()):
				var pip_r: ColorRect = pips[pi] as ColorRect
				pip_r.visible = true
				pip_r.color = ecol if pi < lv else Color(0.18, 0.12, 0.08, 0.90)

	_beast_label.visible = ult_on and RunData.hero_type in ["azlan", "mage"]
	if _beast_label.visible and RunData.hero_type == "mage":
		_beast_label.text = "SURTO SELVAGEM: CHUVA DE METEOROS!"
	var fusions_v: Variant = RunData.get("active_fusions")
	var fusions: Array = fusions_v if typeof(fusions_v) == TYPE_ARRAY else []
	if not ult_on and (not fusions.is_empty() or RunData.plasma_active):
		var names: Array = []
		if fusions.is_empty() and RunData.plasma_active:
			names.append("PLASMA")
		else:
			for fid in fusions:
				names.append(String(RunData.ELEMENT_NAMES.get(String(fid), String(fid))).to_upper())
		_plasma_label.text = "FUSÃO ELITE: %s" % " · ".join(names)
		var fcol: Color = RunData.ELEMENT_COLORS.get(String(fusions[0]) if not fusions.is_empty() else "plasma", RunData.ELEMENT_COLORS["plasma"])
		_plasma_label.add_theme_color_override("font_color", fcol)
		_plasma_label.visible = true
	else:
		_plasma_label.visible = false

	# Habilidades (slots quadrados com cooldown visual) e Prompt
	if hero != null and is_instance_valid(hero):
		var dash_frac: float = 1.0 - hero.dash_cd / maxf(0.01, hero.get_dash_cooldown_max())
		var dash_txt: String = ("%.1f" % hero.dash_cd) if hero.dash_cd > 0.05 else ""
		_update_skill_slot(_dash_slot, dash_frac, dash_txt, hero.dash_cd <= 0.05)

		var act_frac: float = 1.0 - hero.active_cd / maxf(0.01, hero.get_active_cooldown_max())
		var act_txt: String = ("%.1f" % hero.active_cd) if hero.active_cd > 0.05 else ""
		_update_skill_slot(_active_slot, act_frac, act_txt, hero.active_cd <= 0.05)

		if hero.is_ultimate_active():
			var udur: float = float(hero.call("get_ult_duration")) if hero.has_method("get_ult_duration") else HeroAzlan.ULT_DURATION
			var ufrac: float = hero.get_ult_time_left() / maxf(0.1, udur)
			_update_skill_slot(_ult_slot, ufrac, "%.1fs" % hero.get_ult_time_left(), true)
		else:
			var ucharge: float = clampf(RunData.ultimate_charge / 100.0, 0.0, 1.0)
			var uready: bool = RunData.ultimate_charge >= 100.0
			_update_skill_slot(_ult_slot, ucharge, "" if uready else ("%d%%" % int(RunData.ultimate_charge)), uready)

		if hero.current_interactable != null and is_instance_valid(hero.current_interactable):
			_prompt_label.text = "[%s] %s" % [GameManager.describe_action("interact"), hero.current_interactable.get_prompt()]
			_prompt_panel.visible = true
		else:
			_prompt_panel.visible = false

	# Dica temporária
	if _hint_time > 0.0:
		_hint_time -= delta
		_hint_panel.visible = true
		_hint_panel.modulate.a = clampf(_hint_time / 0.6, 0.0, 1.0)
	else:
		_hint_panel.visible = false

	if _reticle != null:
		_reticle.hero_ref = hero
		_reticle.queue_redraw()
	_radar_accum += delta
	if _radar_accum >= 0.055:
		_radar_accum = 0.0
		_radar_frame += 1
		if _radar != null:
			_radar.dungeon_ref = dungeon
			_radar.hero_ref = hero
			_radar.queue_redraw()
		if _offscreen != null:
			_offscreen.dungeon_ref = dungeon
			_offscreen.queue_redraw()


func _on_boss_spawned(b: Node) -> void:
	_boss = b


func show_hint(text: String, duration: float = 4.0) -> void:
	_hint_label.text = text
	_hint_panel.modulate.a = 1.0
	_hint_panel.visible = true
	_hint_time = duration


func _on_hero_damaged(_amount: int, _source: Node) -> void:
	if _vignette_mat == null:
		return
	_vignette_mat.set_shader_parameter("intensity", 1.0)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float): _vignette_mat.set_shader_parameter("intensity", v), 1.0, 0.0, 0.5)
