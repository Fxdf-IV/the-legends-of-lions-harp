# scripts/ui/ui_kit.gd
# Fábrica de elementos de interface HD-2D: fontes OFL embarcadas (Cinzel + Inter),
# molduras 9-slice dark-fantasy em madeira/latão, ícones pixel-art e tokens do DESIGN.md.
class_name UIKit
extends RefCounted

const C_BG: Color = Color(0.078, 0.051, 0.035, 0.94)        # #140D09 nogueira profunda
const C_PANEL: Color = Color(0.137, 0.090, 0.063, 0.96)     # #231710 nogueira escura
const C_BORDER: Color = Color(0.620, 0.463, 0.251)          # #9E7640 latão envelhecido
const C_GOLD: Color = Color(0.910, 0.769, 0.494)            # #E8C47E ouro/latão claro
const C_BRASS: Color = Color(0.620, 0.463, 0.251)           # #9E7640 bronze/latão
const C_WOOD_DARK: Color = Color(0.114, 0.075, 0.051, 0.96) # #1D130D nogueira queimada
const C_PARCHMENT_DIM: Color = Color(0.176, 0.118, 0.078, 0.95) # #2D1E14 pergaminho escuro
const C_ARCANE: Color = Color(0.690, 0.490, 0.980)
const C_TEXT: Color = Color(0.957, 0.910, 0.808)            # creme pergaminho
const C_MUTED: Color = Color(0.769, 0.694, 0.588)           # pergaminho suave
const C_RED: Color = Color(0.875, 0.439, 0.376)
const C_GOOD: Color = Color(0.518, 0.922, 0.635)
const C_WARM: Color = Color(0.980, 0.710, 0.320)
const C_LIGHTNING: Color = Color(0.514, 0.796, 0.831)
const C_FIRE: Color = Color(0.933, 0.608, 0.333)
const C_BTN: Color = Color(0.188, 0.125, 0.082, 0.96)       # couro/nogueira oleada
const C_BTN_HOVER: Color = Color(0.275, 0.180, 0.110, 0.99) # âmbar-nogueira iluminado
const C_BTN_PRESSED: Color = Color(0.114, 0.075, 0.051, 1.0)# nogueira pressionada
const C_DANGER: Color = Color(0.32, 0.09, 0.09, 0.96)
const C_DANGER_HOVER: Color = Color(0.46, 0.13, 0.12, 0.99)

const UI_DIR: String = "res://assets/ui/"
const FONTS_DIR: String = "res://assets/fonts/"
const SPRITE_DIR: String = "res://assets/sprites/game2d/"

const ICON_ALIASES: Dictionary = {
	"blink": "blink",
	"mana_flow": "mana_flow",
	"shockwave": "shockwave",
	"wild_surge": "wild_surge",
}

static var _title_font: Font = null
static var _body_font: Font = null
static var _body_bold_font: Font = null
static var _tex_cache: Dictionary = {}
static var _box_cache: Dictionary = {}
static var _weapon_tex_cache: Dictionary = {}


static func clear_cache() -> void:
	_title_font = null
	_body_font = null
	_body_bold_font = null
	_tex_cache.clear()
	_box_cache.clear()
	_weapon_tex_cache.clear()


static func bg(alpha: float = 0.9) -> Color:
	return Color(C_BG.r, C_BG.g, C_BG.b, alpha)


static func panel_col(alpha: float = 0.95) -> Color:
	return Color(C_PANEL.r, C_PANEL.g, C_PANEL.b, alpha)


static func title_font() -> Font:
	if _title_font == null:
		var path: String = FONTS_DIR + "Cinzel-Bold.ttf"
		if ResourceLoader.exists(path):
			var base: Font = load(path)
			if base != null:
				var fv := FontVariation.new()
				fv.base_font = base
				fv.variation_opentype = {"wght": 700}
				_title_font = fv
		if _title_font == null:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
			f.font_weight = 700
			_title_font = f
	return _title_font


static func body_font(bold: bool = false) -> Font:
	if bold:
		if _body_bold_font == null:
			var p_sb: String = FONTS_DIR + "Inter-SemiBold.ttf"
			if ResourceLoader.exists(p_sb):
				_body_bold_font = load(p_sb)
			if _body_bold_font == null:
				var sf := SystemFont.new()
				sf.font_names = PackedStringArray(["Inter", "Segoe UI", "sans-serif"])
				sf.font_weight = 600
				_body_bold_font = sf
		return _body_bold_font
	if _body_font == null:
		var p_reg: String = FONTS_DIR + "Inter-Regular.ttf"
		if ResourceLoader.exists(p_reg):
			_body_font = load(p_reg)
		if _body_font == null:
			var sf2 := SystemFont.new()
			sf2.font_names = PackedStringArray(["Inter", "Segoe UI", "sans-serif"])
			_body_font = sf2
	return _body_font


static func ui_tex(rel_path: String) -> Texture2D:
	if _tex_cache.has(rel_path):
		return _tex_cache[rel_path]
	var full: String = UI_DIR + rel_path
	var t: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_tex_cache[rel_path] = t
	return t


static func ui_icon(icon_name: String, px: int = 18) -> TextureRect:
	var resolved: String = String(ICON_ALIASES.get(icon_name, icon_name))
	var tex: Texture2D = ui_tex("icons/icon_%s.png" % resolved)
	if tex == null and resolved != "star":
		tex = ui_tex("icons/icon_star.png")
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(px, px)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func weapon_icon_tex(weapon: WeaponData) -> Texture2D:
	if weapon != null and weapon.sprite != null:
		return weapon.sprite
	var wkey: String = "weapon_sword"
	if weapon != null:
		var wtex_map := {
			0: "weapon_sword",
			1: "weapon_axe",
			2: "weapon_spear",
			3: "weapon_bow",
			4: "weapon_light_crossbow",
			5: "weapon_twin_daggers",
			6: "weapon_mace",
			7: "weapon_hammer",
			8: "weapon_staff",
			9: "weapon_tome",
			10: "weapon_orb",
			11: "weapon_throwing_knives",
		}
		wkey = String(wtex_map.get(int(weapon.weapon_type), "weapon_sword"))
		if RunData.hero_type == "cleric":
			if int(weapon.weapon_type) == 8 and ResourceLoader.exists(SPRITE_DIR + "weapon_censer.png"):
				wkey = "weapon_censer"
			elif int(weapon.weapon_type) == 10 and ResourceLoader.exists(SPRITE_DIR + "weapon_holy_bolt.png"):
				wkey = "weapon_holy_bolt"
	if _weapon_tex_cache.has(wkey):
		return _weapon_tex_cache[wkey]
	var full: String = SPRITE_DIR + wkey + ".png"
	if not ResourceLoader.exists(full):
		full = SPRITE_DIR + "weapon_sword.png"
	var t: Texture2D = load(full) if ResourceLoader.exists(full) else null
	_weapon_tex_cache[wkey] = t
	return t


static func icon_medallion(tex: Texture2D, icon_px: int = 44, accent: Color = C_BRASS, pad: int = 5, bg_col: Color = Color(0.098, 0.067, 0.047, 0.96)) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(icon_px, icon_px)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(tr)
	p.set_meta("icon_rect", tr)
	return p


static func progress_pips(current: int, maximum: int, active_col: Color = C_GOLD) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total: int = maxi(1, maximum)
	var cur: int = clampi(current, 0, total)
	for i in range(total):
		var pip := PanelContainer.new()
		pip.custom_minimum_size = Vector2(14, 10)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(2)
		sb.set_border_width_all(1)
		if i < cur:
			sb.bg_color = active_col
			sb.border_color = active_col.lightened(0.28)
		else:
			sb.bg_color = Color(0.090, 0.060, 0.042, 0.92)
			sb.border_color = Color(C_BRASS.r, C_BRASS.g, C_BRASS.b, 0.45)
		pip.add_theme_stylebox_override("panel", sb)
		hb.add_child(pip)
	return hb


static func milestone_banner(title: String, subtitle: String, accent: Color = C_GOLD) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.108, 0.068, 0.96).lerp(Color(accent.r * 0.22, accent.g * 0.16, accent.b * 0.18, 0.96), 0.30)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(9)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 9
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hb)
	hb.add_child(ui_icon("star", 22))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var t := label(title, 16, accent.lightened(0.18), HORIZONTAL_ALIGNMENT_CENTER, 3)
	t.add_theme_font_override("font", title_font())
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(t)
	if subtitle != "":
		var s := label(subtitle, 13, C_TEXT, HORIZONTAL_ALIGNMENT_CENTER, 2)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(s)
	hb.add_child(ui_icon("star", 22))
	return p


static func tex_box(tex_name: String, margin: int = 12, pad_h: int = 12, pad_v: int = 9, tint: Color = Color.WHITE) -> StyleBox:
	# Molduras 64x64 / 56x56 têm rebites e cantoneiras contidos em 0..9px: garante margem >= 10px
	var eff_margin: int = maxi(margin, 10)
	var key: String = "%s|%d|%d|%d|%s" % [tex_name, eff_margin, pad_h, pad_v, tint.to_html()]
	if _box_cache.has(key):
		return _box_cache[key]
	var t: Texture2D = ui_tex(tex_name + ".png")
	if t == null:
		var fb: StyleBoxFlat = style_box(C_WOOD_DARK, C_BRASS, 2, 7, pad_h)
		_box_cache[key] = fb
		return fb
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = eff_margin
	sb.texture_margin_right = eff_margin
	sb.texture_margin_top = eff_margin
	sb.texture_margin_bottom = eff_margin
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.modulate_color = tint
	_box_cache[key] = sb
	return sb


# Entrada de modal: fade + leve zoom com rebote. Roda com o jogo pausado e ignora o hitstop.
static func pop_in(root: Control, from_scale: float = 0.965) -> void:
	if root == null:
		return
	var vp: Viewport = root.get_viewport()
	if vp != null:
		root.pivot_offset = vp.get_visible_rect().size * 0.5
	root.modulate.a = 0.0
	root.scale = Vector2.ONE * from_scale
	var tw: Tween = root.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(root, "modulate:a", 1.0, 0.16)
	tw.tween_property(root, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# Revela filhos de um container em sequência (resultado, listas), ignorando espaçadores vazios.
static func stagger_in(container: Control, step: float = 0.06, start: float = 0.12) -> void:
	var i: int = 0
	for c in container.get_children():
		if not (c is CanvasItem):
			continue
		if c.get_class() == "Control":
			continue
		(c as CanvasItem).modulate.a = 0.0
		var tw: Tween = c.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.set_ignore_time_scale(true)
		tw.tween_interval(start + i * step)
		tw.tween_property(c, "modulate:a", 1.0, 0.18)
		i += 1


static func style_box(bg: Color, border: Color = C_BORDER, border_w: int = 2, radius: int = 7, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.border_width_bottom = border_w + 1
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.65
	return sb


static func pill_box(bg: Color, border: Color = C_BORDER, pad_h: int = 10, pad_v: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func label(text: String, size: int = 18, color: Color = C_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 4) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if size >= 24:
		l.add_theme_font_override("font", title_font())
	else:
		l.add_theme_font_override("font", body_font(size >= 17))
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02))
		l.add_theme_constant_override("outline_size", outline)
	return l


static func button(text: String, size: int = 20, min_width: float = 260.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, maxf(42.0, size * 2.15))
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", body_font(true))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.48, 0.44, 0.40))
	b.add_theme_stylebox_override("normal", tex_box("btn_normal", 12, 14, 8))
	b.add_theme_stylebox_override("hover", tex_box("btn_hover", 12, 14, 8))
	b.add_theme_stylebox_override("pressed", tex_box("btn_pressed", 12, 14, 8))
	b.add_theme_stylebox_override("focus", tex_box("btn_hover", 12, 14, 8))
	b.add_theme_stylebox_override("disabled", tex_box("btn_normal", 12, 14, 8, Color(0.65, 0.65, 0.65, 0.72)))
	b.set_meta("_created_ms", Time.get_ticks_msec())
	b.mouse_entered.connect(func(): AudioManager.play("ui_click", 0.22, 0.0))
	b.focus_entered.connect(func():
		if b.is_visible_in_tree() and Time.get_ticks_msec() - int(b.get_meta("_created_ms", 0)) > 180:
			AudioManager.play("ui_click", 0.18, 0.0)
	)
	b.pressed.connect(func(): AudioManager.play("ui_click", 0.6, 0.0))
	return b


static func danger_button(text: String, size: int = 18, min_width: float = 240.0) -> Button:
	var b: Button = button(text, size, min_width)
	b.add_theme_color_override("font_color", Color(0.98, 0.80, 0.76))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.92))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.92))
	b.add_theme_stylebox_override("normal", style_box(C_DANGER, Color(0.68, 0.25, 0.25), 2, 6, 10))
	b.add_theme_stylebox_override("hover", style_box(C_DANGER_HOVER, C_RED, 2, 6, 10))
	b.add_theme_stylebox_override("focus", style_box(C_DANGER_HOVER, C_RED, 2, 6, 10))
	b.add_theme_stylebox_override("pressed", style_box(Color(0.22, 0.06, 0.07, 1.0), C_RED, 2, 6, 10))
	return b


static func divider(accent: Color = C_GOLD, alpha: float = 0.35, thickness: int = 1) -> HSeparator:
	var sep := HSeparator.new()
	var line := StyleBoxLine.new()
	line.color = Color(accent.r, accent.g, accent.b, alpha)
	line.thickness = thickness
	line.grow_begin = 0.0
	line.grow_end = 0.0
	sep.add_theme_stylebox_override("separator", line)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return sep


static func keycap(text: String, size: int = 12, accent: Color = C_GOLD) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pill_box(Color(0.095, 0.063, 0.043, 0.95), Color(accent.r, accent.g, accent.b, 0.72), 7, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := label(text, size, accent, HORIZONTAL_ALIGNMENT_CENTER, 2)
	lbl.add_theme_font_override("font", body_font(true))
	p.add_child(lbl)
	return p


static func stat_chip(icon_name: String, text: String, col: Color = C_TEXT, icon_px: int = 15, bg_col: Color = Color(0.118, 0.078, 0.055, 0.94)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", pill_box(bg_col, Color(C_BRASS.r, C_BRASS.g, C_BRASS.b, 0.62), 9, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ui_icon(icon_name, icon_px))
	var lbl := label(text, 13, col, HORIZONTAL_ALIGNMENT_LEFT, 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)
	p.add_child(hb)
	p.set_meta("label", lbl)
	return p


static func fit_modal_scroll(scroll: ScrollContainer, content: Control, max_h: float = 540.0) -> void:
	if scroll == null or content == null or not is_instance_valid(scroll) or not is_instance_valid(content):
		return
	var h: float = minf(content.get_combined_minimum_size().y + 4.0, max_h)
	scroll.custom_minimum_size.y = maxf(60.0, h)


static func safe_focus(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var cb := func():
		if is_instance_valid(ctrl) and ctrl.is_inside_tree() and ctrl.is_visible_in_tree():
			ctrl.grab_focus()
	cb.call_deferred()


static func primary_button(text: String, size: int = 24, min_width: float = 320.0) -> Button:
	var b: Button = button(text, size, min_width)
	b.add_theme_font_override("font", title_font())
	b.add_theme_color_override("font_color", Color(0.99, 0.93, 0.76))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.86))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.97, 0.86))
	b.add_theme_stylebox_override("normal", tex_box("btn_primary", 12, 18, 10))
	b.add_theme_stylebox_override("hover", tex_box("btn_primary_hover", 12, 18, 10))
	b.add_theme_stylebox_override("focus", tex_box("btn_primary_hover", 12, 18, 10))
	b.add_theme_stylebox_override("pressed", tex_box("btn_pressed", 12, 18, 10))
	return b


static func panel(bg: Color = C_PANEL, _border: Color = C_BORDER) -> PanelContainer:
	var p := PanelContainer.new()
	var warm_tint: Color = Color(1.0, 1.0, 1.0, clampf(bg.a / 0.94, 0.85, 1.0))
	p.add_theme_stylebox_override("panel", tex_box("panel_frame", 14, 14, 12, warm_tint))
	return p


static func bar(fill: Color, size: Vector2, bg: Color = Color(0.075, 0.047, 0.035, 0.94)) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = size
	b.min_value = 0.0
	b.max_value = 1.0
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg
	sb_bg.set_corner_radius_all(3)
	sb_bg.border_color = Color(C_BRASS.r, C_BRASS.g, C_BRASS.b, 0.78)
	sb_bg.set_border_width_all(1)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = fill
	sb_fill.set_corner_radius_all(2)
	b.add_theme_stylebox_override("background", sb_bg)
	b.add_theme_stylebox_override("fill", sb_fill)
	return b


static func set_bar_color(b: ProgressBar, fill: Color) -> void:
	var sb: StyleBoxFlat = b.get_theme_stylebox("fill") as StyleBoxFlat
	if sb != null:
		sb.bg_color = fill


static func dim_rect(alpha: float = 0.65) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.03, 0.025, 0.028, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


static func format_time(seconds: float) -> String:
	var s: int = int(seconds)
	return "%02d:%02d" % [s / 60, s % 60]
