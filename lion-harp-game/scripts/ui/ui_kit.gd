# scripts/ui/ui_kit.gd
# Fábrica de elementos de interface. Cores = tokens do DESIGN.md (fundo #10181b, painel #1c292b,
# borda #596052, texto #f0e4c8, secundário #b5b7a4, ouro #d9ad60, dano #df7060, raio #83cbd4, fogo #ee9b55).
# Títulos serifados (fonte do sistema com fallbacks), corpo na fonte padrão legível.
class_name UIKit
extends RefCounted

const C_BG: Color = Color(0.063, 0.094, 0.106, 0.94)
const C_PANEL: Color = Color(0.110, 0.161, 0.169, 0.96)
const C_BORDER: Color = Color(0.349, 0.376, 0.322)
const C_GOLD: Color = Color(0.851, 0.678, 0.376)
const C_TEXT: Color = Color(0.941, 0.894, 0.784)
const C_MUTED: Color = Color(0.710, 0.718, 0.643)
const C_RED: Color = Color(0.875, 0.439, 0.376)
const C_LIGHTNING: Color = Color(0.514, 0.796, 0.831)
const C_FIRE: Color = Color(0.933, 0.608, 0.333)
const C_BTN: Color = Color(0.125, 0.180, 0.188, 0.96)
const C_BTN_HOVER: Color = Color(0.173, 0.247, 0.255, 0.99)
const C_BTN_PRESSED: Color = Color(0.212, 0.298, 0.302, 1.0)

static var _title_font: Font = null


static func clear_cache() -> void:
	_title_font = null


static func bg(alpha: float = 0.9) -> Color:
	return Color(C_BG.r, C_BG.g, C_BG.b, alpha)


static func panel_col(alpha: float = 0.95) -> Color:
	return Color(C_PANEL.r, C_PANEL.g, C_PANEL.b, alpha)


static func title_font() -> Font:
	if _title_font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
		f.font_weight = 700
		_title_font = f
	return _title_font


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


# Revela filhos de um container em sequência (resultado, listas).
static func stagger_in(container: Control, step: float = 0.06, start: float = 0.12) -> void:
	var i: int = 0
	for c in container.get_children():
		if not (c is CanvasItem):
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


static func pill_box(bg: Color, border: Color = C_BORDER, pad_h: int = 12, pad_v: int = 5) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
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
	if size >= 26:
		l.add_theme_font_override("font", title_font())
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02))
		l.add_theme_constant_override("outline_size", outline)
	return l


static func button(text: String, size: int = 20, min_width: float = 260.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_width, size * 2.2)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", C_GOLD)
	b.add_theme_color_override("font_focus_color", C_GOLD)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.4))
	b.add_theme_stylebox_override("normal", style_box(C_BTN))
	b.add_theme_stylebox_override("hover", style_box(C_BTN_HOVER, C_GOLD))
	b.add_theme_stylebox_override("pressed", style_box(C_BTN_PRESSED, C_GOLD))
	b.add_theme_stylebox_override("focus", style_box(C_BTN_HOVER, C_GOLD))
	b.add_theme_stylebox_override("disabled", style_box(Color(0.09, 0.12, 0.13, 0.9), Color(0.24, 0.27, 0.24)))
	b.mouse_entered.connect(func(): AudioManager.play("ui_click", 0.25, 0.0))
	b.pressed.connect(func(): AudioManager.play("ui_click", 0.6, 0.0))
	return b


static func panel(bg: Color = C_PANEL, border: Color = C_BORDER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style_box(bg, border, 2, 8, 13))
	return p


static func bar(fill: Color, size: Vector2, bg: Color = Color(0.04, 0.03, 0.04, 0.92)) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = size
	b.min_value = 0.0
	b.max_value = 1.0
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = bg
	sb_bg.set_corner_radius_all(4)
	sb_bg.border_color = Color(C_BORDER.r, C_BORDER.g, C_BORDER.b, 0.9)
	sb_bg.set_border_width_all(1)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = fill
	sb_fill.set_corner_radius_all(3)
	b.add_theme_stylebox_override("background", sb_bg)
	b.add_theme_stylebox_override("fill", sb_fill)
	return b


static func set_bar_color(b: ProgressBar, fill: Color) -> void:
	var sb: StyleBoxFlat = b.get_theme_stylebox("fill") as StyleBoxFlat
	if sb != null:
		sb.bg_color = fill


static func dim_rect(alpha: float = 0.65) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.035, 0.04, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


static func format_time(seconds: float) -> String:
	var s: int = int(seconds)
	return "%02d:%02d" % [s / 60, s % 60]
