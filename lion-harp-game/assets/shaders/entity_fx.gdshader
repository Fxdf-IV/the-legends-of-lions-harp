shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float outline_width : hint_range(0.0, 3.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.65, 0.25, 0.0);
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.45, 0.15, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec4 base = vec4(tex.rgb * tint_color.rgb, tex.a * tint_color.a);
	float min_neighbor = 1.0;
	float max_neighbor = 0.0;

	if (outline_width > 0.0 || rim_color.a > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * max(outline_width, 1.0);
		vec2 u1 = UV + vec2(px.x, 0.0);
		vec2 u2 = UV - vec2(px.x, 0.0);
		vec2 u3 = UV + vec2(0.0, px.y);
		vec2 u4 = UV - vec2(0.0, px.y);
		float a1 = (u1.x >= 0.0 && u1.x <= 1.0 && u1.y >= 0.0 && u1.y <= 1.0) ? texture(TEXTURE, u1).a : 0.0;
		float a2 = (u2.x >= 0.0 && u2.x <= 1.0 && u2.y >= 0.0 && u2.y <= 1.0) ? texture(TEXTURE, u2).a : 0.0;
		float a3 = (u3.x >= 0.0 && u3.x <= 1.0 && u3.y >= 0.0 && u3.y <= 1.0) ? texture(TEXTURE, u3).a : 0.0;
		float a4 = (u4.x >= 0.0 && u4.x <= 1.0 && u4.y >= 0.0 && u4.y <= 1.0) ? texture(TEXTURE, u4).a : 0.0;
		max_neighbor = max(max(a1, a2), max(a3, a4));
		min_neighbor = min(min(a1, a2), min(a3, a4));
	}

	if (base.a < 0.05 && outline_width > 0.0 && max_neighbor > 0.15 && dissolve_amount < 0.2) {
		COLOR = vec4(outline_color.rgb, outline_color.a * max_neighbor * tint_color.a);
	} else {
		vec4 out_col = base;
		if (base.a > 0.05 && rim_color.a > 0.0 && min_neighbor < 0.15) {
			out_col.rgb = mix(out_col.rgb, rim_color.rgb * 1.45, rim_color.a);
		}
		if (dissolve_amount > 0.0 && out_col.a > 0.05) {
			vec2 cell = floor(UV * vec2(textureSize(TEXTURE, 0)) * 0.5);
			float n = _hash21(cell);
			if (n < dissolve_amount) {
				out_col.a = 0.0;
			} else if (n < dissolve_amount + 0.16) {
				out_col.rgb = dissolve_edge_color.rgb * 2.1;
			}
		}
		if (flash_amount > 0.0 && out_col.a > 0.05) {
			out_col.rgb = mix(out_col.rgb, flash_color.rgb * 1.55, flash_amount);
		}
		COLOR = out_col;
	}
}
