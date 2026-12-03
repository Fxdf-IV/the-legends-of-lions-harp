# scripts/ui/ui_kit.gd
# Fábrica de elementos de interface com o estilo do protótipo (obsidiana, bronze e pergaminho).
class_name UIKit
extends RefCounted

const C_BG: Color = Color(0.08, 0.06, 0.07, 0.94)
const C_PANEL: Color = Color(0.14, 0.10, 0.09, 0.96)
const C_BORDER: Color = Color(0.68, 0.50, 0.27)
const C_GOLD: Color = Color(0.98, 0.82, 0.44)
const C_TEXT: Color = Color(0.96, 0.91, 0.84)
const C_MUTED: Color = Color(0.72, 0.65, 0.58)
const C_RED: Color = Color(0.88, 0.24, 0.22)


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
	b.add_theme_stylebox_override("normal", style_box(Color(0.20, 0.14, 0.11, 0.96)))
	b.add_theme_stylebox_override("hover", style_box(Color(0.31, 0.21, 0.14, 0.99), C_GOLD))
	b.add_theme_stylebox_override("pressed", style_box(Color(0.39, 0.26, 0.15, 1.0), C_GOLD))
	b.add_theme_stylebox_override("focus", style_box(Color(0.31, 0.21, 0.14, 0.99), C_GOLD))
	b.add_theme_stylebox_override("disabled", style_box(Color(0.14, 0.12, 0.11, 0.9), Color(0.3, 0.26, 0.22)))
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
	sb_bg.border_color = Color(0.34, 0.24, 0.14, 0.9)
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
	r.color = Color(0.02, 0.01, 0.02, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


static func format_time(seconds: float) -> String:
	var s: int = int(seconds)
	return "%02d:%02d" % [s / 60, s % 60]
