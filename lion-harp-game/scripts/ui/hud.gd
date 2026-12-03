# scripts/ui/hud.gd
# HUD da dungeon: retrato dinâmico, vida/XP, relógio em medalhão, arsenal com infusões,
# habilidades, minimapa tático, estado de recuo/crítico, chefe e dicas.
class_name GameHUD
extends CanvasLayer

var hero: HeroBase = null
var dungeon: Node = null

var _portrait: TextureRect
var _portrait_frame: PanelContainer
var _tex_portrait_normal: Texture2D
var _tex_portrait_raged: Texture2D
var _hp_bar: ProgressBar
var _hp_label: Label
var _stats_label: Label
var _xp_bar: ProgressBar
var _level_label: Label
var _timer_label: Label
var _timer_sub: Label
var _gold_label: Label
var _kills_label: Label
var _slots: Array = []
var _dash_bar: ProgressBar
var _active_bar: ProgressBar
var _ult_bar: ProgressBar
var _ult_label: Label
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
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _boss_name: Label
var _hint_panel: PanelContainer
var _hint_label: Label
var _hint_time: float = 0.0
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _vignette: ColorRect
var _vignette_mat: ShaderMaterial
var _boss: Node = null
var _weapon_tex_cache: Dictionary = {}
var _radar: MiniRadar = null
var _offscreen: OffscreenIndicators = null
var _reticle: AimReticle = null
var _pulse_t: float = 0.0
var _last_ult_on: int = -1
var _hp_bar_mode: int = -1
var _ult_bar_mode: int = -1
var _boss_bar_mode: String = ""
var _radar_accum: float = 0.0
var _radar_frame: int = 0
var _frame_style_normal: StyleBoxFlat
var _frame_style_raged: StyleBoxFlat


class MiniRadar extends Control:
	var dungeon_ref: Node = null
	var hero_ref: HeroBase = null
	const ARENA_SIZE_FALLBACK: Vector2 = Vector2(2560.0, 1664.0)

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x <= 4.0 or sz.y <= 4.0:
			return
		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.04, 0.06, 0.72))
		var arena_size: Vector2 = ARENA_SIZE_FALLBACK
		if dungeon_ref != null and is_instance_valid(dungeon_ref):
			var arena_rect: Variant = dungeon_ref.get("ARENA")
			if arena_rect is Rect2:
				arena_size = (arena_rect as Rect2).size
		var sc: Vector2 = Vector2(sz.x / arena_size.x, sz.y / arena_size.y)

		if dungeon_ref != null and is_instance_valid(dungeon_ref):
			var blocks: Variant = dungeon_ref.get("_block_rects")
			if typeof(blocks) == TYPE_ARRAY:
				for r in blocks:
					var br: Rect2 = Rect2(r.position * sc, r.size * sc)
					draw_rect(br, Color(0.32, 0.30, 0.42, 0.9))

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

		draw_rect(Rect2(Vector2(1, 1), sz - Vector2(2, 2)), Color(0.55, 0.42, 0.24, 0.55), false, 1.0)


# Setas discretas na margem da tela apontando para chefe, baú e fonte quando fora do enquadramento.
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
		if is_instance_valid(fnt_v) and fnt_v is Node2D and bool(fnt_v.get("enabled")) and RunData.hp < RunData.max_hp * 0.5:
			_draw_arrow_to(xform, rect, center, (fnt_v as Node2D).global_position, Color(0.35, 0.9, 1.0))

		var mr_v: Variant = dungeon_ref.get("_merchant")
		if is_instance_valid(mr_v) and mr_v is Node2D and bool(mr_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (mr_v as Node2D).global_position, Color(0.4, 1.0, 0.55))

		var lr_v: Variant = dungeon_ref.get("_lore_stone")
		if is_instance_valid(lr_v) and lr_v is Node2D and bool(lr_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (lr_v as Node2D).global_position, Color(0.62, 0.92, 1.0))

		var pt_v: Variant = dungeon_ref.get("_extraction_portal")
		if is_instance_valid(pt_v) and pt_v is Node2D and bool(pt_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (pt_v as Node2D).global_position, Color(0.35, 0.95, 1.0))

		var cp_v: Variant = dungeon_ref.get("_challenge_portal")
		if is_instance_valid(cp_v) and cp_v is Node2D and bool(cp_v.get("enabled")):
			_draw_arrow_to(xform, rect, center, (cp_v as Node2D).global_position, Color(0.86, 0.54, 1.0))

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
		var pts := PackedVector2Array([pos + dir * 10.0, pos - dir * 7.0 + side * 7.0, pos - dir * 7.0 - side * 7.0])
		draw_colored_polygon(pts, color)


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
	var portrait_file: String = "mage.png" if RunData.hero_type == "mage" else ("rogue.png" if RunData.hero_type == "rogue" else ("paladin.png" if RunData.hero_type == "paladin" else ("cleric.png" if RunData.hero_type == "cleric" else "azlan.png")))
	_tex_portrait_normal = load(HeroAzlan.SPRITE_DIR + portrait_file)
	_tex_portrait_raged = load(HeroAzlan.SPRITE_DIR + "azlan_raged.png")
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

	# Barra de XP no topo da tela
	_xp_bar = UIKit.bar(Color(0.36, 0.78, 1.0), Vector2(0, 9))
	_xp_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_xp_bar.offset_bottom = 9
	root.add_child(_xp_bar)

	# Painel do Herói: Retrato + Nível + HP + Atributos (canto superior esquerdo)
	var hp_panel := UIKit.panel(UIKit.bg(0.88))
	hp_panel.position = Vector2(16, 18)
	root.add_child(hp_panel)
	var hp_outer := HBoxContainer.new()
	hp_outer.add_theme_constant_override("separation", 10)
	hp_panel.add_child(hp_outer)

	_frame_style_normal = UIKit.style_box(UIKit.panel_col(0.95), UIKit.C_GOLD, 2, 6, 3)
	_frame_style_raged = UIKit.style_box(Color(0.24, 0.08, 0.06, 0.96), Color(1.0, 0.35, 0.18), 2, 6, 3)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.custom_minimum_size = Vector2(54, 54)
	_portrait_frame.add_theme_stylebox_override("panel", _frame_style_normal)
	hp_outer.add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.texture = _tex_portrait_normal
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_frame.add_child(_portrait)

	var hp_vb := VBoxContainer.new()
	hp_vb.add_theme_constant_override("separation", 3)
	hp_outer.add_child(hp_vb)
	var row := HBoxContainer.new()
	hp_vb.add_child(row)
	_level_label = UIKit.label("Nv 1", 19, UIKit.C_GOLD)
	row.add_child(_level_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_hp_label = UIKit.label("HP 100/100", 17)
	row.add_child(_hp_label)
	_hp_bar = UIKit.bar(Color(0.84, 0.20, 0.20), Vector2(246, 16))
	hp_vb.add_child(_hp_bar)
	_stats_label = UIKit.label("FOR 0 · DEX 0 · CON 0", 12, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_LEFT, 2)
	hp_vb.add_child(_stats_label)

	# Pills táticos abaixo do HP (Crítico de Troca e Recuo -35%)
	var pills_row := HBoxContainer.new()
	pills_row.position = Vector2(16, 114)
	pills_row.add_theme_constant_override("separation", 8)
	root.add_child(pills_row)
	_crit_pill = PanelContainer.new()
	_crit_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.24, 0.16, 0.05, 0.92), UIKit.C_GOLD))
	_crit_pill.add_child(UIKit.label("★ CRÍTICO GARANTIDO", 12, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2))
	_crit_pill.visible = false
	pills_row.add_child(_crit_pill)
	_back_pill = PanelContainer.new()
	_back_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.22, 0.11, 0.06, 0.92), Color(1.0, 0.56, 0.25)))
	_back_pill.add_child(UIKit.label("◀ RECUANDO (-35%)", 12, Color(1.0, 0.72, 0.4), HORIZONTAL_ALIGNMENT_CENTER, 2))
	_back_pill.visible = false
	pills_row.add_child(_back_pill)
	_curse_pill = PanelContainer.new()
	_curse_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.24, 0.06, 0.10, 0.92), Color(0.98, 0.28, 0.45)))
	_curse_label = UIKit.label("☠ MALDIÇÃO 2×", 12, Color(1.0, 0.45, 0.58), HORIZONTAL_ALIGNMENT_CENTER, 2)
	_curse_pill.add_child(_curse_label)
	_curse_pill.visible = false
	pills_row.add_child(_curse_pill)
	_crystal_pill = PanelContainer.new()
	_crystal_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.06, 0.18, 0.22, 0.92), Color(0.4, 0.95, 1.0)))
	_crystal_pill.add_child(UIKit.label("❖ CRISTAL PRONTO", 12, Color(0.45, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 2))
	_crystal_pill.visible = false
	pills_row.add_child(_crystal_pill)
	_bounty_pill = PanelContainer.new()
	_bounty_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.24, 0.16, 0.04, 0.94), Color(1.0, 0.78, 0.25)))
	_bounty_label = UIKit.label("⚔ CAÇA 0/10 · 28s", 12, Color(1.0, 0.85, 0.35), HORIZONTAL_ALIGNMENT_CENTER, 2)
	_bounty_pill.add_child(_bounty_label)
	_bounty_pill.visible = false
	pills_row.add_child(_bounty_pill)
	_flow_pill = PanelContainer.new()
	_flow_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.08, 0.16, 0.26, 0.94), Color(0.45, 0.92, 1.0)))
	_flow_label = UIKit.label("★ FLUXO ARCANO 0/5", 12, Color(0.55, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 2)
	_flow_pill.add_child(_flow_label)
	_flow_pill.visible = false
	pills_row.add_child(_flow_pill)
	_stealth_pill = PanelContainer.new()
	_stealth_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.06, 0.22, 0.16, 0.94), Color(0.45, 0.95, 0.72)))
	_stealth_pill.add_child(UIKit.label("◈ INVISÍVEL (STEALTH)", 12, Color(0.55, 0.98, 0.76), HORIZONTAL_ALIGNMENT_CENTER, 2))
	_stealth_pill.visible = false
	pills_row.add_child(_stealth_pill)
	_challenge_pill = PanelContainer.new()
	_challenge_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.18, 0.08, 0.26, 0.94), Color(0.88, 0.56, 1.0)))
	_challenge_label = UIKit.label("✦ DESAFIO 0/5 · 30s", 12, Color(0.92, 0.68, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 2)
	_challenge_pill.add_child(_challenge_label)
	_challenge_pill.visible = false
	pills_row.add_child(_challenge_pill)
	_glyph_pill = PanelContainer.new()
	_glyph_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.14, 0.10, 0.22, 0.94), Color(0.72, 0.58, 1.0)))
	_glyph_label = UIKit.label("❖ GLIFO", 12, Color(0.8, 0.68, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 2)
	_glyph_pill.add_child(_glyph_label)
	_glyph_pill.visible = false
	pills_row.add_child(_glyph_pill)
	_conduit_pill = PanelContainer.new()
	_conduit_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.22, 0.18, 0.05, 0.94), UIKit.C_GOLD))
	_conduit_pill.add_child(UIKit.label("☀ CONDUÍTE DIVINO", 12, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2))
	_conduit_pill.visible = false
	pills_row.add_child(_conduit_pill)
	_streak_pill = PanelContainer.new()
	_streak_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.22, 0.17, 0.05, 0.94), UIKit.C_GOLD))
	_streak_label = UIKit.label("🔥 SEQUÊNCIA ×0", 12, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 2)
	_streak_pill.add_child(_streak_label)
	_streak_pill.visible = false
	pills_row.add_child(_streak_pill)
	_shrine_pill = PanelContainer.new()
	_shrine_pill.add_theme_stylebox_override("panel", UIKit.pill_box(Color(0.05, 0.20, 0.17, 0.94), Color(0.55, 1.0, 0.85)))
	_shrine_label = UIKit.label("✦ BÊNÇÃO · 0s", 12, Color(0.55, 1.0, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 2)
	_shrine_pill.add_child(_shrine_label)
	_shrine_pill.visible = false
	pills_row.add_child(_shrine_pill)

	# Medalhão do Relógio & Chefe (centro superior)
	var t_panel := UIKit.panel(UIKit.bg(0.84), Color(0.35, 0.38, 0.32, 0.85))
	_place(t_panel, Control.PRESET_CENTER_TOP, Vector2(-150, 16))
	t_panel.custom_minimum_size = Vector2(300, 0)
	root.add_child(t_panel)
	var tbox := VBoxContainer.new()
	tbox.add_theme_constant_override("separation", 2)
	t_panel.add_child(tbox)
	_timer_label = UIKit.label("00:00", 30, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 6)
	tbox.add_child(_timer_label)
	_timer_sub = UIKit.label("", 13, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tbox.add_child(_timer_sub)
	_boss_box = VBoxContainer.new()
	_boss_box.visible = false
	tbox.add_child(_boss_box)
	_boss_name = UIKit.label("ZUMBI ELITE", 15, Color(0.92, 0.62, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_boss_box.add_child(_boss_name)
	_boss_bar = UIKit.bar(Color(0.65, 0.22, 0.8), Vector2(270, 13))
	_boss_box.add_child(_boss_bar)

	# Recursos (canto superior direito)
	var res_panel := UIKit.panel(UIKit.bg(0.88))
	_place(res_panel, Control.PRESET_TOP_RIGHT, Vector2(-196, 18))
	res_panel.custom_minimum_size = Vector2(180, 0)
	root.add_child(res_panel)
	var res_vb := VBoxContainer.new()
	res_vb.add_theme_constant_override("separation", 2)
	res_panel.add_child(res_vb)
	_gold_label = UIKit.label("◆ Ouro 0", 17, UIKit.C_GOLD)
	res_vb.add_child(_gold_label)
	_kills_label = UIKit.label("✦ Abates 0", 15, UIKit.C_MUTED)
	res_vb.add_child(_kills_label)

	# Arsenal (inferior central)
	var slots_box := HBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 10)
	_place(slots_box, Control.PRESET_CENTER_BOTTOM, Vector2(-285, -92))
	root.add_child(slots_box)
	for i in range(RunData.MAX_WEAPON_SLOTS):
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(182, 72)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		p.add_child(hb)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(44, 44)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(icon)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		var key := UIKit.label("[%d]" % (i + 1), 12, UIKit.C_MUTED)
		var nm := UIKit.label("—", 15)
		var inf := UIKit.label("", 12)
		vb.add_child(key)
		vb.add_child(nm)
		vb.add_child(inf)
		slots_box.add_child(p)
		_slots.append({"panel": p, "icon": icon, "name": nm, "inf": inf})
	_plasma_label = UIKit.label("◆ PLASMA ATIVO — Fogo marca · Raio detona", 15, RunData.ELEMENT_COLORS["plasma"], HORIZONTAL_ALIGNMENT_CENTER)
	_place(_plasma_label, Control.PRESET_CENTER_BOTTOM, Vector2(-250, -122))
	_plasma_label.custom_minimum_size = Vector2(500, 0)
	_plasma_label.visible = false
	root.add_child(_plasma_label)
	_beast_label = UIKit.label("◆ FORMA BESTIAL — GARRAS ATIVAS (IMORTAL · GOLPES CURAM)", 15, Color(1.0, 0.45, 0.25), HORIZONTAL_ALIGNMENT_CENTER)
	_place(_beast_label, Control.PRESET_CENTER_BOTTOM, Vector2(-320, -122))
	_beast_label.custom_minimum_size = Vector2(640, 0)
	_beast_label.visible = false
	root.add_child(_beast_label)

	# Habilidades (inferior esquerdo)
	var ab_panel := UIKit.panel(UIKit.bg(0.88))
	_place(ab_panel, Control.PRESET_BOTTOM_LEFT, Vector2(16, -152))
	root.add_child(ab_panel)
	var ab_vb := VBoxContainer.new()
	ab_vb.add_theme_constant_override("separation", 4)
	ab_panel.add_child(ab_vb)
	var dash_title: String = "Blink Arcano" if RunData.hero_type == "mage" else ("Passo de Sombra" if RunData.hero_type == "rogue" else ("Investida de Escudo" if RunData.hero_type == "paladin" else ("Passo Etéreo" if RunData.hero_type == "cleric" else "Passo do Predador")))
	var act_title: String = "Onda de Choque" if RunData.hero_type == "mage" else ("Bomba de Fumaça" if RunData.hero_type == "rogue" else ("Julgamento" if RunData.hero_type == "paladin" else ("Chama Guia" if RunData.hero_type == "cleric" else "Ponteiro de Ferro")))
	var ult_title: String = "Chuva de Meteoros" if RunData.hero_type == "mage" else ("X-Strike" if RunData.hero_type == "rogue" else ("Santuário Inviolável" if RunData.hero_type == "paladin" else ("Intervenção Divina" if RunData.hero_type == "cleric" else "Desafiando a Morte")))
	_dash_bar = _ability_row(ab_vb, "%s  [%s]" % [dash_title, GameManager.describe_action("dash")], Color(0.55, 0.88, 1.0) if RunData.hero_type == "mage" else (Color(0.55, 0.95, 0.72) if RunData.hero_type == "rogue" else (Color(1.0, 0.88, 0.36) if RunData.hero_type == "paladin" else (Color(1.0, 0.94, 0.58) if RunData.hero_type == "cleric" else Color(0.95, 0.8, 0.5)))))
	_active_bar = _ability_row(ab_vb, "%s  [%s]" % [act_title, GameManager.describe_action("active_skill")], Color(1.0, 0.5, 0.35))
	_ult_label = UIKit.label("%s  [%s]" % [ult_title, GameManager.describe_action("ultimate")], 13, UIKit.C_TEXT)
	ab_vb.add_child(_ult_label)
	_ult_bar = UIKit.bar(Color(0.9, 0.3, 0.2), Vector2(232, 10))
	ab_vb.add_child(_ult_bar)

	# Minimapa Tático (canto inferior direito)
	var radar_panel := UIKit.panel(UIKit.bg(0.88))
	_place(radar_panel, Control.PRESET_BOTTOM_RIGHT, Vector2(-196, -148))
	radar_panel.custom_minimum_size = Vector2(180, 132)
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

	# Banner de dica (pill elegante) e prompt de interação
	_hint_panel = PanelContainer.new()
	_hint_panel.add_theme_stylebox_override("panel", UIKit.pill_box(UIKit.bg(0.88), UIKit.C_BORDER, 18, 8))
	_place(_hint_panel, Control.PRESET_CENTER_BOTTOM, Vector2(-420, -196))
	_hint_panel.custom_minimum_size = Vector2(840, 0)
	_hint_panel.visible = false
	root.add_child(_hint_panel)
	_hint_label = UIKit.label("", 17, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 4)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_panel.add_child(_hint_label)

	_prompt_panel = PanelContainer.new()
	_prompt_panel.add_theme_stylebox_override("panel", UIKit.pill_box(UIKit.panel_col(0.92), UIKit.C_GOLD, 16, 6))
	_place(_prompt_panel, Control.PRESET_CENTER, Vector2(-220, 68))
	_prompt_panel.custom_minimum_size = Vector2(440, 0)
	_prompt_panel.visible = false
	root.add_child(_prompt_panel)
	_prompt_label = UIKit.label("", 18, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4)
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


func _place(c: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x
	c.offset_bottom = offset.y
	c.grow_horizontal = Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_END


func _ability_row(parent: Control, text: String, color: Color) -> ProgressBar:
	parent.add_child(UIKit.label(text, 13, UIKit.C_TEXT))
	var b := UIKit.bar(color, Vector2(232, 8))
	parent.add_child(b)
	return b


func _process(delta: float) -> void:
	_pulse_t += delta
	var ult_on: bool = hero != null and is_instance_valid(hero) and hero.is_ultimate_active()

	# Retrato, HP, XP, nível e status
	var hp_frac: float = clampf(RunData.hp / maxf(1.0, RunData.max_hp), 0.0, 1.0)
	_hp_bar.value = hp_frac
	if int(ult_on) != _last_ult_on:
		_last_ult_on = int(ult_on)
		if RunData.hero_type != "azlan":
			_portrait.texture = _tex_portrait_normal
		else:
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
			UIKit.set_bar_color(_hp_bar, Color(0.84, 0.20, 0.20))

	var sh_val: int = int(ceil(float(hero.call("get_shield_hp")))) if (hero != null and is_instance_valid(hero) and hero.has_method("get_shield_hp")) else 0
	_hp_label.text = ("HP %d/%d (+%d ESC)" % [int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp, sh_val]) if sh_val > 0 else ("HP %d/%d" % [int(ceil(maxf(RunData.hp, 0.0))), RunData.max_hp])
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
	_gold_label.text = "◆ Ouro %d" % RunData.gold
	_kills_label.text = "✦ Abates %d" % RunData.kills

	_crit_pill.visible = bool(RunData.peek_attack_flag("guaranteed_crit", false)) and not ult_on
	_back_pill.visible = hero != null and is_instance_valid(hero) and hero.is_backpedaling
	if _curse_pill != null:
		var cursed: bool = RunData.is_cursed()
		_curse_pill.visible = cursed
		if cursed:
			_curse_label.text = "☠ MALDIÇÃO 2× · %ds" % int(ceil(RunData.curse_time_left))
	if _crystal_pill != null:
		_crystal_pill.visible = RunData.has_escape_crystal
	if _bounty_pill != null:
		var b_on: bool = dungeon != null and bool(dungeon.get("bounty_active"))
		_bounty_pill.visible = b_on
		if b_on:
			_bounty_label.text = "⚔ CAÇA %d/%d · %ds" % [int(dungeon.get("bounty_kills")), int(dungeon.get("bounty_target")), int(ceil(float(dungeon.get("bounty_time_left"))))]
	if _flow_pill != null:
		if RunData.hero_type == "mage" and hero != null and is_instance_valid(hero) and hero.has_method("get_mana_stack_cap"):
			var stacks: int = int(hero.get("mana_stacks"))
			var cap: int = int(hero.call("get_mana_stack_cap"))
			_flow_pill.visible = stacks > 0
			_flow_label.text = ("★ FLUXO ARCANO (%d/%d)!" if stacks >= cap else "✦ MANA %d/%d") % [stacks, cap]
		else:
			_flow_pill.visible = false
	if _stealth_pill != null:
		_stealth_pill.visible = hero != null and is_instance_valid(hero) and hero.has_method("is_stealthed") and bool(hero.call("is_stealthed"))
	if _challenge_pill != null:
		var ch_on: bool = dungeon != null and bool(dungeon.get("challenge_active"))
		_challenge_pill.visible = ch_on
		if ch_on:
			_challenge_label.text = "✦ DESAFIO %d/%d · %ds" % [int(dungeon.get("challenge_kills")), int(dungeon.get("challenge_target")), int(ceil(float(dungeon.get("challenge_time_left"))))]
	if _glyph_pill != null:
		var glyph_id: String = String(RunData.get("active_glyph"))
		_glyph_pill.visible = glyph_id != ""
		if glyph_id != "":
			var glyph_names := {"vanguard": "Vanguarda", "alchemist": "Alquimista", "reaper": "Ceifador", "bastion": "Bastião"}
			_glyph_label.text = "❖ GLIFO: %s" % String(glyph_names.get(glyph_id, glyph_id.capitalize()))
	if _conduit_pill != null:
		_conduit_pill.visible = RunData.hero_type == "cleric" and hero != null and is_instance_valid(hero) and hero.has_method("is_conduit_charged") and bool(hero.call("is_conduit_charged"))
	if _streak_pill != null:
		var streak: int = int(RunData.get("killstreak"))
		_streak_pill.visible = streak >= 5
		if streak >= 5:
			var streak_col: Color = Color(0.85, 0.45, 1.0) if streak >= 50 else (Color(1.0, 0.48, 0.25) if streak >= 25 else UIKit.C_GOLD)
			_streak_label.text = "🔥 SEQUÊNCIA ×%d" % streak
			_streak_label.add_theme_color_override("font_color", streak_col)
	if _shrine_pill != null:
		var shrine_t: float = float(RunData.get("shrine_buff_time"))
		_shrine_pill.visible = shrine_t > 0.0
		if shrine_t > 0.0:
			_shrine_label.text = "✦ BÊNÇÃO · %ds" % int(ceil(shrine_t))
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
			_boss_bar.value = clampf(_boss.hp / _boss.max_hp, 0.0, 1.0)
			_boss_name.text = bname.to_upper() + ("  · FÚRIA" if _boss.enraged else "")
		else:
			_boss_box.visible = false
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
			var border: Color = UIKit.C_GOLD if active else Color(0.35, 0.28, 0.22)
			var bg: Color = Color(0.17, 0.25, 0.25, 0.95) if active else UIKit.bg(0.84)
			s["panel"].add_theme_stylebox_override("panel", UIKit.style_box(bg, border, 3 if active else 2, 7, 8))
		s["panel"].modulate = Color(0.45, 0.35, 0.35, 0.75) if beast_override else Color.WHITE
		s["name"].text = w.weapon_name if w != null else "— vazio —"
		s["name"].add_theme_color_override("font_color", UIKit.C_TEXT if w != null else UIKit.C_MUTED)
		var icon: TextureRect = s["icon"]
		if w != null:
			var wtex: Texture2D = w.sprite
			if wtex == null:
				var wtex_map := {0: "weapon_sword", 1: "weapon_axe", 2: "weapon_spear", 3: "weapon_bow", 4: "weapon_crossbow", 5: "weapon_dagger", 6: "weapon_mace", 7: "weapon_hammer", 8: "weapon_staff", 9: "weapon_tome", 10: "weapon_orb"}
				var wkey: String = String(wtex_map.get(int(w.weapon_type), "weapon_sword"))
				if RunData.hero_type == "cleric":
					if int(w.weapon_type) == 8 and ResourceLoader.exists(HeroAzlan.SPRITE_DIR + "weapon_censer.png"):
						wkey = "weapon_censer"
					elif int(w.weapon_type) == 10 and ResourceLoader.exists(HeroAzlan.SPRITE_DIR + "weapon_holy_bolt.png"):
						wkey = "weapon_holy_bolt"
				if not _weapon_tex_cache.has(wkey):
					_weapon_tex_cache[wkey] = load(HeroAzlan.SPRITE_DIR + wkey + ".png")
				wtex = _weapon_tex_cache[wkey]
			icon.texture = wtex
			icon.visible = wtex != null
		else:
			icon.texture = null
			icon.visible = false
		var inf: Dictionary = RunData.get_infusion(i)
		if inf.is_empty():
			s["inf"].text = ""
		else:
			var lv: int = int(inf["level"])
			var el: String = String(inf["element"])
			s["inf"].text = "%s %s" % [RunData.ELEMENT_NAMES.get(el, el.capitalize()), ["", "I", "II", "III"][lv]]
			s["inf"].add_theme_color_override("font_color", RunData.ELEMENT_COLORS.get(el, UIKit.C_TEXT))
	_beast_label.visible = ult_on and RunData.hero_type == "azlan"
	var fusions_v: Variant = RunData.get("active_fusions")
	var fusions: Array = fusions_v if typeof(fusions_v) == TYPE_ARRAY else []
	if not ult_on and (not fusions.is_empty() or RunData.plasma_active):
		var names: Array = []
		if fusions.is_empty() and RunData.plasma_active:
			names.append("PLASMA")
		else:
			for fid in fusions:
				names.append(String(RunData.ELEMENT_NAMES.get(String(fid), String(fid))).to_upper())
		_plasma_label.text = "◆ FUSÃO ELITE: %s" % " · ".join(names)
		var fcol: Color = RunData.ELEMENT_COLORS.get(String(fusions[0]) if not fusions.is_empty() else "plasma", RunData.ELEMENT_COLORS["plasma"])
		_plasma_label.add_theme_color_override("font_color", fcol)
		_plasma_label.visible = true
	else:
		_plasma_label.visible = false

	# Habilidades e Prompt
	if hero != null and is_instance_valid(hero):
		_dash_bar.value = 1.0 - hero.dash_cd / maxf(0.01, hero.get_dash_cooldown_max())
		_active_bar.value = 1.0 - hero.active_cd / maxf(0.01, hero.get_active_cooldown_max())
		if hero.is_ultimate_active():
			var udur: float = float(hero.call("get_ult_duration")) if hero.has_method("get_ult_duration") else HeroAzlan.ULT_DURATION
			_ult_bar.value = hero.get_ult_time_left() / maxf(0.1, udur)
			if _ult_bar_mode != 0:
				_ult_bar_mode = 0
				UIKit.set_bar_color(_ult_bar, Color(1.0, 0.85, 0.3))
			var uactive_title: String = "CHUVA DE METEOROS" if RunData.hero_type == "mage" else ("X-STRIKE" if RunData.hero_type == "rogue" else ("SANTUÁRIO INVIOLÁVEL" if RunData.hero_type == "paladin" else ("INTERVENÇÃO DIVINA" if RunData.hero_type == "cleric" else "DESAFIANDO A MORTE")))
			_ult_label.text = "%s  %.1fs" % [uactive_title, hero.get_ult_time_left()]
		else:
			_ult_bar.value = RunData.ultimate_charge / 100.0
			var is_ready: bool = RunData.ultimate_charge >= 100.0
			var next_mode: int = 1 if is_ready else 2
			if _ult_bar_mode != next_mode:
				_ult_bar_mode = next_mode
				UIKit.set_bar_color(_ult_bar, Color(1.0, 0.55, 0.2) if is_ready else Color(0.9, 0.3, 0.2))
			var uidle_title: String = "Chuva de Meteoros" if RunData.hero_type == "mage" else ("X-Strike" if RunData.hero_type == "rogue" else ("Santuário Inviolável" if RunData.hero_type == "paladin" else ("Intervenção Divina" if RunData.hero_type == "cleric" else "Desafiando a Morte")))
			_ult_label.text = "%s  [%s]%s" % [uidle_title, GameManager.describe_action("ultimate"), "  PRONTA!" if is_ready else ""]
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
